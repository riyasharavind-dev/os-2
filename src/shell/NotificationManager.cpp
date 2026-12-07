#include "NotificationManager.hpp"
#include "os/common/Logger.hpp"

namespace os::shell {

NotificationManager::NotificationManager(QObject* parent)
    : QObject(parent) {
    hideTimer_.setSingleShot(true);
    hideTimer_.setInterval(6000);
    connect(&hideTimer_, &QTimer::timeout, this, &NotificationManager::clear);
}

void NotificationManager::notify(const QString& title,
                                 const QString& message,
                                 const QString& source) {
    title_ = title.trimmed();
    message_ = message.trimmed();
    source_ = source.trimmed();
    hasNotification_ = !title_.isEmpty() || !message_.isEmpty();

    if (hasNotification_) {
        common::Logger::info("NotificationManager",
                             "Notification [" +
                             (source_.isEmpty() ? std::string("System") : source_.toStdString()) +
                             "]: " + title_.toStdString());
        hideTimer_.start();
    } else {
        hideTimer_.stop();
    }

    emit notificationChanged();
}

void NotificationManager::clear() {
    if (!hasNotification_) {
        return;
    }
    hideTimer_.stop();
    hasNotification_ = false;
    title_.clear();
    message_.clear();
    source_.clear();
    emit notificationChanged();
}

} // namespace os::shell
