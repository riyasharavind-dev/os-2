#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <memory>
#include <vector>

namespace os::shell {

class AppRegistry;

/**
 * @brief Extensible provider interface for Universal OS Search.
 */
class ISearchProvider {
public:
    virtual ~ISearchProvider() = default;
    virtual QString providerId() const = 0;
    virtual QVariantList search(const QString& normalizedQuery) const = 0;
};

/**
 * @brief Centralized search service supporting modular providers (apps now; files/settings later).
 */
class SearchService : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(QVariantList appResults READ appResults NOTIFY resultsChanged)

public:
    explicit SearchService(AppRegistry* appRegistry, QObject* parent = nullptr);

    QString query() const { return query_; }
    void setQuery(const QString& query);

    QVariantList appResults() const { return appResults_; }

    Q_INVOKABLE void clear();
    Q_INVOKABLE void refresh();

signals:
    void queryChanged();
    void resultsChanged();

private:
    std::vector<std::unique_ptr<ISearchProvider>> providers_;
    QString query_;
    QVariantList appResults_;
};

} // namespace os::shell
