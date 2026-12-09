#include "AddressResolver.hpp"

#include <QRegularExpression>
#include <QStringList>
#include <QUrl>

namespace os::shell {

QString AddressResolver::normalizeInput(const QString& input) {
    return input.trimmed();
}

bool AddressResolver::isValidDomain(const QString& domain) {
    if (domain.isEmpty()) {
        return false;
    }
    const QStringList labels = domain.split('.', Qt::SkipEmptyParts);
    if (labels.size() < 2) {
        return false;
    }
    static const QRegularExpression labelRe(QStringLiteral("^[a-zA-Z0-9-]+$"));
    for (const QString& label : labels) {
        if (label.isEmpty() || label.length() > 63 || label.startsWith('-') || label.endsWith('-')) {
            return false;
        }
        if (!labelRe.match(label).hasMatch()) {
            return false;
        }
    }
    static const QRegularExpression tldAlphaRe(QStringLiteral("[a-zA-Z]"));
    return labels.last().length() >= 2 && tldAlphaRe.match(labels.last()).hasMatch();
}

bool AddressResolver::isValidIpAddress(const QString& ip) {
    const QStringList parts = ip.split('.', Qt::SkipEmptyParts);
    if (parts.size() != 4) {
        return false;
    }
    for (const QString& part : parts) {
        bool ok = false;
        const int num = part.toInt(&ok);
        if (!ok || num < 0 || num > 255) {
            return false;
        }
        if (part.length() > 1 && part.startsWith('0')) {
            return false;
        }
    }
    return true;
}

bool AddressResolver::isLocalhostOrIp(const QString& input) {
    const QString lower = input.toLower();
    if (lower == QStringLiteral("localhost")) {
        return true;
    }
    if (isValidIpAddress(input)) {
        return true;
    }
    const int slashPos = input.indexOf('/');
    const QString hostPort = slashPos > 0 ? input.left(slashPos) : input;
    if (hostPort.startsWith(QStringLiteral("localhost:"), Qt::CaseInsensitive)) {
        const QStringList parts = hostPort.split(':');
        if (parts.size() == 2) {
            bool ok = false;
            const int port = parts[1].toInt(&ok);
            return ok && port >= 1 && port <= 65535;
        }
    }
    if (hostPort.contains(':')) {
        const QStringList parts = hostPort.split(':');
        if (parts.size() == 2 && isValidIpAddress(parts[0])) {
            bool ok = false;
            const int port = parts[1].toInt(&ok);
            return ok && port >= 1 && port <= 65535;
        }
    }
    return false;
}

bool AddressResolver::containsValidDomain(const QString& input) {
    if (input.contains(' ')) {
        return false;
    }
    QString host = input;
    if (host.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive)) {
        host = host.mid(7);
    } else if (host.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive)) {
        host = host.mid(8);
    }
    const int slashPos = host.indexOf('/');
    if (slashPos > 0) {
        host = host.left(slashPos);
    }
    const int colonPos = host.indexOf(':');
    if (colonPos > 0) {
        const QString portStr = host.mid(colonPos + 1);
        bool ok = false;
        const int port = portStr.toInt(&ok);
        if (!ok || port < 1 || port > 65535) {
            return false;
        }
        host = host.left(colonPos);
    }
    return isValidDomain(host);
}

bool AddressResolver::looksLikeUrl(const QString& userInput) {
    const QString input = normalizeInput(userInput);
    if (input.isEmpty() || input.contains(' ')) {
        return false;
    }
    if (input.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive) ||
        input.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive) ||
        input.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
        return true;
    }
    if (isLocalhostOrIp(input)) {
        return true;
    }
    if (containsValidDomain(input)) {
        return true;
    }
    return false;
}

QString AddressResolver::buildSearchUrl(const QString& query, const QString& searchProvider) {
    const QString trimmed = normalizeInput(query);
    if (trimmed.isEmpty()) {
        return {};
    }
    const QString encoded = QString::fromUtf8(QUrl::toPercentEncoding(trimmed));
    const QString engine = searchProvider.trimmed().toLower();
    if (engine == QStringLiteral("bing")) {
        return QStringLiteral("https://www.bing.com/search?q=") + encoded;
    }
    if (engine == QStringLiteral("duckduckgo")) {
        return QStringLiteral("https://duckduckgo.com/?q=") + encoded;
    }
    return QStringLiteral("https://www.google.com/search?q=") + encoded;
}

QString AddressResolver::resolve(const QString& userInput, const QString& searchProvider) {
    const QString input = normalizeInput(userInput);
    if (input.isEmpty()) {
        return {};
    }
    if (looksLikeUrl(input)) {
        if (input.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive) ||
            input.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive) ||
            input.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
            return input;
        }
        const QString scheme = isLocalhostOrIp(input)
            ? QStringLiteral("http://")
            : QStringLiteral("https://");
        return scheme + input;
    }
    return buildSearchUrl(input, searchProvider);
}

} // namespace os::shell
