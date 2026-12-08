#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

namespace os::shell {

/**
 * @brief Discovers eligible login-capable local Linux user accounts from /etc/passwd.
 */
class UserAccounts : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList accounts READ accounts NOTIFY accountsChanged)
    Q_PROPERTY(QString lastUsedUsername READ lastUsedUsername NOTIFY accountsChanged)

public:
    explicit UserAccounts(QObject* parent = nullptr);

    QVariantList accounts() const { return accounts_; }
    QString lastUsedUsername() const { return lastUsedUsername_; }

    Q_INVOKABLE void refresh();
    static void recordLastUsedUser(const QString& username);

signals:
    void accountsChanged();

private:
    static QString readLastUsedUser();
    static QString resolveAvatarUrl(const QString& username, const QString& homeDir);

    QVariantList accounts_;
    QString lastUsedUsername_;
};

} // namespace os::shell
