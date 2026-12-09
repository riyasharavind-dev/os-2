#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <deque>

namespace os::shell {

struct NotificationItem {
    quint64 id = 0;
    QString title;
    QString message;
    QString source;
    QString actionType;
    QString actionTarget;
    qint64 timestampMs = 0;
    bool read = false;
};

/**
 * @brief Centralized OS notification manager backing both Island and Notification Center.
 */
class NotificationManager : public QObject {
    Q_OBJECT

    // Active Island preview state
    Q_PROPERTY(bool hasNotification READ hasNotification NOTIFY islandChanged)
    Q_PROPERTY(quint64 activeId READ activeId NOTIFY islandChanged)
    Q_PROPERTY(QString title READ title NOTIFY islandChanged)
    Q_PROPERTY(QString message READ message NOTIFY islandChanged)
    Q_PROPERTY(QString source READ source NOTIFY islandChanged)

    // Persistent Notification Center history state
    Q_PROPERTY(QVariantList notifications READ notifications NOTIFY historyChanged)
    Q_PROPERTY(int unreadCount READ unreadCount NOTIFY historyChanged)
    Q_PROPERTY(bool doNotDisturb READ doNotDisturb WRITE setDoNotDisturb NOTIFY doNotDisturbChanged)

public:
    explicit NotificationManager(QObject* parent = nullptr);

    bool hasNotification() const { return hasActiveIsland_; }
    quint64 activeId() const { return activeIsland_.id; }
    QString title() const { return activeIsland_.title; }
    QString message() const { return activeIsland_.message; }
    QString source() const { return activeIsland_.source; }

    QVariantList notifications() const { return historyVariant_; }
    int unreadCount() const { return unreadCount_; }
    bool doNotDisturb() const { return doNotDisturb_; }
    Q_INVOKABLE void setDoNotDisturb(bool enabled);

    /**
     * @brief Enqueues a notification to both Notification Center history and Island.
     */
    Q_INVOKABLE void notify(const QString& title,
                          const QString& message,
                          const QString& source = QString());

    /**
     * @brief Enqueues a notification with an optional navigation destination.
     */
    Q_INVOKABLE void notifyWithAction(const QString& title,
                                    const QString& message,
                                    const QString& source,
                                    const QString& actionType,
                                    const QString& actionTarget);

    Q_INVOKABLE void dismissNotification(quint64 id);
    Q_INVOKABLE void clearAll();
    Q_INVOKABLE void markRead(quint64 id);
    Q_INVOKABLE void openNotification(quint64 id);
    Q_INVOKABLE void clear();

signals:
    void islandChanged();
    void historyChanged();
    void doNotDisturbChanged();
    void navigateRequested(const QString& actionType, const QString& actionTarget);

private:
    void advanceIslandQueue();
    void rebuildHistoryVariant();
    static QString formatRelativeTime(qint64 timestampMs, qint64 nowMs);

    quint64 nextId_ = 1;
    std::deque<NotificationItem> history_;
    std::deque<NotificationItem> islandQueue_;
    NotificationItem activeIsland_;
    bool hasActiveIsland_ = false;

    QVariantList historyVariant_;
    int unreadCount_ = 0;
    bool doNotDisturb_ = false;

    QTimer hideTimer_;
    QTimer relativeTimeTimer_;
};

} // namespace os::shell
