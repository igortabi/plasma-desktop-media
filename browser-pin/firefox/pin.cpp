#include "fake-input-client.h"
#include "plasma-window-management-client.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QRegularExpression>
#include <QThread>

#include <algorithm>
#include <cstdio>
#include <linux/input-event-codes.h>
#include <list>
#include <memory>

namespace
{
struct Window
{
    org_kde_plasma_window *proxy;
    unsigned pid = 0;
    bool active = false;
};

struct Seat
{
    org_kde_plasma_window_management *manager = nullptr;
    org_kde_kwin_fake_input *input = nullptr;
    std::list<Window> windows;

    bool isActive(unsigned pid) const
    {
        return std::any_of(windows.begin(), windows.end(), [pid](const auto &window) {
            return window.active && window.pid == pid;
        });
    }

    auto windowCount(unsigned pid) const
    {
        return std::count_if(windows.begin(), windows.end(), [pid](const auto &window) {
            return window.pid == pid;
        });
    }
};

int windowEvent(const void *, void *target, uint32_t, const wl_message *event, wl_argument *args)
{
    auto &window = *static_cast<Window *>(wl_proxy_get_user_data(static_cast<wl_proxy *>(target)));
    const QByteArrayView name(event->name);
    if (name == "pid_changed") {
        window.pid = args[0].u;
    } else if (name == "state_changed") {
        window.active = args[0].u & ORG_KDE_PLASMA_WINDOW_MANAGEMENT_STATE_ACTIVE;
    } else if (name == "unmapped") {
        window.pid = 0;
        window.active = false;
    }
    return 0;
}

int managerEvent(const void *, void *target, uint32_t, const wl_message *event, wl_argument *args)
{
    auto &seat = *static_cast<Seat *>(wl_proxy_get_user_data(static_cast<wl_proxy *>(target)));
    if (QByteArrayView(event->name) == "window_with_uuid") {
        auto *proxy = org_kde_plasma_window_management_get_window_by_uuid(seat.manager, args[1].s);
        auto &window = seat.windows.emplace_back(Window{proxy});
        wl_proxy_add_dispatcher(reinterpret_cast<wl_proxy *>(proxy), windowEvent, nullptr, &window);
    }
    return 0;
}

void global(void *data, wl_registry *registry, uint32_t id, const char *interface, uint32_t version)
{
    auto &seat = *static_cast<Seat *>(data);
    const QByteArrayView name(interface);
    if (name == org_kde_plasma_window_management_interface.name && version >= 13) {
        seat.manager = static_cast<org_kde_plasma_window_management *>(
            wl_registry_bind(registry, id, &org_kde_plasma_window_management_interface, 13));
        wl_proxy_add_dispatcher(reinterpret_cast<wl_proxy *>(seat.manager), managerEvent, nullptr, &seat);
    } else if (name == org_kde_kwin_fake_input_interface.name && version >= 4) {
        seat.input = static_cast<org_kde_kwin_fake_input *>(
            wl_registry_bind(registry, id, &org_kde_kwin_fake_input_interface, 4));
    }
}

void globalRemoved(void *, wl_registry *, uint32_t) {}
const wl_registry_listener registryListener{global, globalRemoved};

QVariantMap metadata(const QDBusConnection &bus, const QString &service)
{
    auto message = QDBusMessage::createMethodCall(service, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    message.setArguments({QStringLiteral("org.mpris.MediaPlayer2.Player"), QStringLiteral("Metadata")});
    const QDBusReply<QDBusVariant> reply = bus.call(message, QDBus::Block, 750);
    return reply.isValid() ? qdbus_cast<QVariantMap>(reply.value().variant()) : QVariantMap{};
}

int fail(const char *reason)
{
    std::fputs(reason, stderr);
    std::fputc('\n', stderr);
    return 1;
}
}

int main(int argc, char **argv)
{
    const QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() != 3) {
        return fail("Firefox Picture-in-Picture requires a browser session and video URL.");
    }
    const auto &service = args[1];
    const auto &url = args[2];
    const QRegularExpression serviceName(QStringLiteral("^org\\.mpris\\.MediaPlayer2\\.plasma-browser-integration(?:-\\d+)?$"));
    if (!serviceName.match(service).hasMatch()) {
        return fail("Firefox needs a running Plasma Integration session.");
    }

    const auto bus = QDBusConnection::sessionBus();
    auto identityRequest = QDBusMessage::createMethodCall(service, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    identityRequest.setArguments({QStringLiteral("org.mpris.MediaPlayer2"), QStringLiteral("Identity")});
    const QDBusReply<QDBusVariant> identity = bus.call(identityRequest, QDBus::Block, 750);
    const QRegularExpression firefox(QStringLiteral("\\b(?:firefox|librewolf|waterfox)\\b"),
        QRegularExpression::CaseInsensitiveOption);
    if (!identity.isValid() || !firefox.match(identity.value().variant().toString()).hasMatch()) {
        return fail("The selected media session is no longer Firefox.");
    }
    const auto session = metadata(bus, service);
    const unsigned pid = session.value(QStringLiteral("kde:pid")).toUInt();
    if (!pid || session.value(QStringLiteral("xesam:url")).toString() != url) {
        return fail("The Firefox video changed. Try again on the current video.");
    }

    const std::unique_ptr<wl_display, decltype(&wl_display_disconnect)> display(wl_display_connect(nullptr), wl_display_disconnect);
    if (!display) {
        return fail("Opening Firefox Picture-in-Picture from the widget requires Plasma Wayland.");
    }
    Seat seat;
    auto *registry = wl_display_get_registry(display.get());
    wl_registry_add_listener(registry, &registryListener, &seat);
    if (wl_display_roundtrip(display.get()) < 0 || !seat.input || !seat.manager) {
        return fail("KWin did not provide the Firefox shortcut controls.");
    }

    const auto raise = QDBusMessage::createMethodCall(service, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.mpris.MediaPlayer2"), QStringLiteral("Raise"));
    if (bus.call(raise, QDBus::Block, 750).type() == QDBusMessage::ErrorMessage) {
        return fail("Plasma Integration could not open the playing Firefox tab.");
    }

    // Raise is asynchronous in the browser extension. Give it time to select the tab.
    QThread::msleep(250);
    for (int attempt = 0; attempt < 20; ++attempt) {
        if (wl_display_roundtrip(display.get()) < 0) {
            break;
        }
        if (seat.isActive(pid)) {
            const auto current = metadata(bus, service);
            if (current.value(QStringLiteral("kde:pid")).toUInt() != pid
                || current.value(QStringLiteral("xesam:url")).toString() != url) {
                return fail("The Firefox video changed. Try again on the current video.");
            }
            if (wl_display_roundtrip(display.get()) < 0 || !seat.isActive(pid)) {
                break;
            }
            const auto previousCount = seat.windowCount(pid);
            org_kde_kwin_fake_input_authenticate(seat.input, "Desktop Media", "Open Firefox Picture-in-Picture");
            for (const unsigned key : {KEY_LEFTCTRL, KEY_LEFTSHIFT, KEY_RIGHTBRACE}) {
                org_kde_kwin_fake_input_keyboard_key(seat.input, key, 1);
            }
            for (const unsigned key : {KEY_RIGHTBRACE, KEY_LEFTSHIFT, KEY_LEFTCTRL}) {
                org_kde_kwin_fake_input_keyboard_key(seat.input, key, 0);
            }
            for (int wait = 0; wait < 20; ++wait) {
                if (wl_display_roundtrip(display.get()) < 0) {
                    return fail("KWin did not send the Firefox shortcut.");
                }
                if (seat.windowCount(pid) != previousCount) {
                    return 0;
                }
                QThread::msleep(50);
            }
            return fail("Firefox did not open a Picture-in-Picture window.");
        }
        QThread::msleep(50);
    }
    return fail("Firefox could not take focus. Focus the video tab and try again.");
}
