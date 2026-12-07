#pragma once

#include <QObject>
#include <QString>
#include <QTimer>

namespace os::shell {

/**
 * @brief Centralized OS notification manager backing the desktop Island UI.
 */
class NotificationManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool hasNotification READ hasNotification NOTIFY notificationChanged)
    Q_PROPERTY(QString title READ title NOTIFY notificationChanged)
    Q_PROPERTY(QString message READ message NOTIFY notificationChanged)
    Q_PROPERTY(QString source READ source NOTIFY notificationChanged)

public:
    explicit NotificationManager(QObject* parent = nullptr);

    bool hasNotification() const { return hasNotification_; }
    QString title() const { return title_; }
    QString message() const { return message_; }
    QString source() const { return source_; }

    /**
     * @brief Displays a notification in the desktop Island.
     */
    Q_INVOKABLE void notify(const QString& title,
                          const QString& message,
                          const QString& source = QString());

    Q_INVOKABLE void clear();

signals:
    void notificationChanged();

private:
    bool hasNotification_ = false;
    QString title_;
    QString message_;
    QString source_;
    QTimer hideTimer_;
};

} // namespace os::shell
