#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QStandardPaths>
#include <QObject>
#include <QQmlEngine>
#include <QQmlExtensionPlugin>
#include <QScreen>
#include <QTimer>
#include <QUrl>

class DisplayOutputs final : public QObject
{
    Q_OBJECT

public:
    using QObject::QObject;

    Q_INVOKABLE QScreen *byName(const QString &name) const
    {
        auto *selected = QGuiApplication::primaryScreen();
        for (auto *screen : QGuiApplication::screens()) {
            if (screen->name() == name) {
                selected = screen;
                break;
            }
        }
        if (selected) {
            QQmlEngine::setObjectOwnership(selected, QQmlEngine::CppOwnership);
        }
        return selected;
    }
};

class AudioSync final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    explicit AudioSync(QObject *parent)
        : QObject(parent)
        , assets(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
                 + QStringLiteral("/desktop-media-audio-sync"))
    {
        connect(&process, &QProcess::started, this, [this] {
            if (cancelled) {
                process.terminate();
                return;
            }
            process.write(input);
            input.clear();
            process.closeWriteChannel();
        });
        connect(&process, &QProcess::finished, this, [this](int, QProcess::ExitStatus) {
            finish(QString::fromUtf8(process.readAllStandardOutput()));
        });
        connect(&process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) {
                finish({});
            }
        });
    }

    ~AudioSync() override
    {
        if (process.state() != QProcess::NotRunning) {
            process.disconnect(this);
            process.terminate();
            process.waitForFinished(800);
        }
    }

    bool available() const
    {
        return QFileInfo::exists(assets + QStringLiteral("/match.py"))
            && QFileInfo::exists(assets + QStringLiteral("/whisper-cli"))
            && QFileInfo::exists(assets + QStringLiteral("/ggml-base.en-q5_1.bin"));
    }

    bool busy() const { return running; }

    Q_INVOKABLE void start(const QString &request)
    {
        if (running || !available() || request.size() > 200000) {
            return;
        }

        input = request.toUtf8();
        running = true;
        cancelled = false;
        Q_EMIT busyChanged();
        process.setStandardErrorFile(QProcess::nullDevice());
        process.start(QStringLiteral("/usr/bin/python3"), {assets + QStringLiteral("/match.py")});
    }

    Q_INVOKABLE void cancel()
    {
        if (running) {
            cancelled = true;
            process.terminate();
        }
    }

Q_SIGNALS:
    void busyChanged();
    void result(const QString &response);

private:
    void finish(const QString &payload)
    {
        input.clear();
        running = false;
        Q_EMIT busyChanged();
        if (!cancelled) {
            Q_EMIT result(payload);
        }
    }

    const QString assets;
    QProcess process;
    QByteArray input;
    bool running = false;
    bool cancelled = false;
};

class FirefoxVideoPin final : public QObject
{
    Q_OBJECT

public:
    explicit FirefoxVideoPin(QObject *parent)
        : QObject(parent)
    {
        timeout.setSingleShot(true);
        timeout.setInterval(7000);
        connect(&timeout, &QTimer::timeout, &process, &QProcess::kill);
        connect(&process, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
            timeout.stop();
            const auto error = QString::fromUtf8(process.readAllStandardError()).trimmed();
            Q_EMIT finished(code == 0 && status == QProcess::NormalExit ? QString()
                : error.isEmpty() ? QStringLiteral("Firefox did not respond to the video pin request.") : error);
        });
        connect(&process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) {
                timeout.stop();
                Q_EMIT finished(QStringLiteral("The Firefox video pin helper could not start."));
            }
        });
    }

    Q_INVOKABLE void pin(const QUrl &helper, const QString &service, const QString &url)
    {
        if (process.state() == QProcess::NotRunning) {
            timeout.start();
            process.start(helper.toLocalFile(), {service, url});
        }
    }

Q_SIGNALS:
    void finished(const QString &error);

private:
    QProcess process;
    QTimer timeout;
};

class DesktopMediaOutputsPlugin final : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface/1.0")

public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterSingletonType<DisplayOutputs>(uri, 1, 0, "DisplayOutputs",
            [](QQmlEngine *engine, QJSEngine *) -> QObject * {
                return new DisplayOutputs(engine);
            });
        qmlRegisterSingletonType<FirefoxVideoPin>(uri, 1, 0, "FirefoxVideoPin",
            [](QQmlEngine *engine, QJSEngine *) -> QObject * {
                return new FirefoxVideoPin(engine);
            });
        qmlRegisterSingletonType<AudioSync>(uri, 1, 0, "AudioSync",
            [](QQmlEngine *engine, QJSEngine *) -> QObject * {
                return new AudioSync(engine);
            });
    }
};

#include "outputs.moc"
