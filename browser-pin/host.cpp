#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSocketNotifier>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>
#include <QVariantMap>
#include <cstdio>
#include <unistd.h>

namespace {
const auto browserIntegration = QStringLiteral("org.mpris.MediaPlayer2.plasma-browser-integration");
const QRegularExpression browserServicePattern(
    QStringLiteral("^org\\.mpris\\.MediaPlayer2\\.plasma-browser-integration(?:-[0-9]+)?$"));


QString videoId(const QUrl &url)
{
    const QString host = url.host();
    if (url.scheme() != QStringLiteral("https")
        || (host != QStringLiteral("www.youtube.com")
            && host != QStringLiteral("m.youtube.com")
            && host != QStringLiteral("music.youtube.com")
            && host != QStringLiteral("youtube.com"))) {
        return {};
    }

    static const QRegularExpression embedded(QStringLiteral("^/(?:shorts|live)/([A-Za-z0-9_-]{11})/?$"));
    static const QRegularExpression idPattern(QStringLiteral("^[A-Za-z0-9_-]{11}$"));
    const QString id = url.path() == QStringLiteral("/watch")
        ? QUrlQuery(url).queryItemValue(QStringLiteral("v"))
        : embedded.match(url.path()).captured(1);
    return idPattern.match(id).hasMatch() ? id : QString{};
}
}

class VideoPin : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "local.DesktopVideoPin")
public:
    VideoPin()
    {
        poll.setInterval(1000);
        connect(&poll, &QTimer::timeout, this, &VideoPin::checkCurrentVideo);
        closeGrace.setSingleShot(true);
        connect(&closeGrace, &QTimer::timeout, this, [this] {
            if (!pictureOpen) {
                following = false;
                poll.stop();
            }
        });
    }

public slots:
    bool pinVideo(const QString &address)
    {
        return pinBrowserVideo(address, browserIntegration);
    }

    bool pinBrowserVideo(const QString &address, const QString &playerService)
    {
        if (!browserServicePattern.match(playerService).hasMatch()) {
            return false;
        }
        const QString id = videoId(QUrl(address));
        if (id.isEmpty() || !forward(address)) {
            return false;
        }
        following = true;
        sourceService = playerService;
        ++sourceGeneration;
        lastVideo = id;
        if (!pictureOpen)
            closeGrace.start(6000);
        poll.start();
        return true;
    }

    void setPictureInPictureOpen(bool open)
    {
        pictureOpen = open;
        if (open) {
            closeGrace.stop();
        } else if (following) {
            closeGrace.start(1400);
        }
    }

private:
    bool forward(const QString &address)
    {
        const QByteArray payload = QJsonDocument(QJsonObject{{QStringLiteral("url"), address}})
                                      .toJson(QJsonDocument::Compact);
        const quint32 size = quint32(payload.size());
        return std::fwrite(&size, sizeof(size), 1, stdout) == 1
            && std::fwrite(payload.constData(), 1, size, stdout) == size
            && std::fflush(stdout) == 0;
    }

    void checkCurrentVideo()
    {
        if (!following || !pictureOpen || requestPending)
            return;

        auto message = QDBusMessage::createMethodCall(
            sourceService,
            QStringLiteral("/org/mpris/MediaPlayer2"),
            QStringLiteral("org.freedesktop.DBus.Properties"),
            QStringLiteral("GetAll"));
        message << QStringLiteral("org.mpris.MediaPlayer2.Player");
        auto watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message, 1500), this);
        requestPending = true;
        const auto generation = sourceGeneration;
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, generation] {
            const QDBusPendingReply<QVariantMap> reply = *watcher;
            watcher->deleteLater();
            requestPending = false;
            if (reply.isError() || !following || !pictureOpen || generation != sourceGeneration)
                return;
            const auto properties = reply.value();
            if (properties.value(QStringLiteral("PlaybackStatus")).toString() != QStringLiteral("Playing"))
                return;
            const auto metadata = properties.value(QStringLiteral("Metadata"));
            const auto map = metadata.canConvert<QVariantMap>()
                ? metadata.toMap()
                : qdbus_cast<QVariantMap>(metadata.value<QDBusArgument>());
            const QString address = map.value(QStringLiteral("xesam:url")).toString();
            const QUrl url(address);
            const QString id = videoId(url);
            if (id.isEmpty() || id == lastVideo)
                return;
            if (forward(address))
                lastVideo = id;
        });
    }

    QTimer poll;
    QTimer closeGrace;
    QString lastVideo;
    QString sourceService = browserIntegration;
    quint64 sourceGeneration = 0;
    bool following = false;
    bool pictureOpen = false;
    bool requestPending = false;
};

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QString serviceName = QStringLiteral("local.DesktopVideoPin");
    const auto args = app.arguments();
    if (args.size() >= 3 && args[1] == QStringLiteral("--browser")) {
        const QStringList supported{QStringLiteral("brave"), QStringLiteral("chrome"), QStringLiteral("chromium"),
                                    QStringLiteral("edge"), QStringLiteral("vivaldi"), QStringLiteral("opera")};
        if (!supported.contains(args[2])) {
            return 2;
        }
        serviceName += QLatin1Char('.') + args[2];
    }

    VideoPin bridge;
    auto bus = QDBusConnection::sessionBus();
    if (!bus.registerObject(QStringLiteral("/VideoPin"), &bridge, QDBusConnection::ExportAllSlots)
        || !bus.registerService(serviceName)) {
        return 1;
    }
    QSocketNotifier input(STDIN_FILENO, QSocketNotifier::Read);
    QObject::connect(&input, &QSocketNotifier::activated, &app, [&app] {
        char bytes[4096];
        if (::read(STDIN_FILENO, bytes, sizeof(bytes)) <= 0)
            app.quit();
    });
    return app.exec();
}
#include "host.moc"
