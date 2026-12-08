#include "SearchService.hpp"
#include "AppRegistry.hpp"

#include <QVariantMap>

namespace os::shell {

namespace {

class AppSearchProvider final : public ISearchProvider {
public:
    explicit AppSearchProvider(AppRegistry* registry)
        : registry_(registry) {}

    QString providerId() const override {
        return QStringLiteral("applications");
    }

    QVariantList search(const QString& normalizedQuery) const override {
        if (!registry_) {
            return {};
        }
        const QVariantList allApps = registry_->apps();
        if (normalizedQuery.isEmpty()) {
            return allApps;
        }

        QVariantList nameMatches;
        QVariantList metadataMatches;

        for (const QVariant& v : allApps) {
            const QVariantMap app = v.toMap();
            const QString name = app.value(QStringLiteral("name")).toString();
            const QString id = app.value(QStringLiteral("id")).toString();
            const QString desc = app.value(QStringLiteral("description")).toString();
            const QString cats = app.value(QStringLiteral("categories")).toString();

            if (name.contains(normalizedQuery, Qt::CaseInsensitive) ||
                id.contains(normalizedQuery, Qt::CaseInsensitive)) {
                nameMatches.append(app);
            } else if (desc.contains(normalizedQuery, Qt::CaseInsensitive) ||
                       cats.contains(normalizedQuery, Qt::CaseInsensitive)) {
                metadataMatches.append(app);
            }
        }

        nameMatches.append(metadataMatches);
        return nameMatches;
    }

private:
    AppRegistry* registry_ = nullptr;
};

} // namespace

SearchService::SearchService(AppRegistry* appRegistry, QObject* parent)
    : QObject(parent) {
    providers_.push_back(std::make_unique<AppSearchProvider>(appRegistry));

    if (appRegistry) {
        connect(appRegistry, &AppRegistry::appsChanged, this, &SearchService::refresh);
    }

    refresh();
}

void SearchService::setQuery(const QString& query) {
    if (query_ == query) {
        return;
    }
    query_ = query;
    emit queryChanged();
    refresh();
}

void SearchService::clear() {
    setQuery(QString());
}

void SearchService::refresh() {
    const QString normalized = query_.trimmed();
    QVariantList nextApps;
    for (const auto& provider : providers_) {
        if (provider->providerId() == QStringLiteral("applications")) {
            nextApps = provider->search(normalized);
            break;
        }
    }

    if (appResults_ != nextApps) {
        appResults_ = nextApps;
        emit resultsChanged();
    }
}

} // namespace os::shell
