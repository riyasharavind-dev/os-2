#pragma once

#include <QString>

namespace os::shell {

/**
 * @brief Qt6 port of the standalone Browser AddressResolver.
 *
 * Distinguishes explicit URLs, IPv4/localhost targets, and domain+path inputs
 * from ordinary search queries with URL-safe percent encoding.
 */
class AddressResolver {
public:
    static QString normalizeInput(const QString& input);
    static bool isValidDomain(const QString& domain);
    static bool isValidIpAddress(const QString& ip);
    static bool isLocalhostOrIp(const QString& input);
    static bool containsValidDomain(const QString& input);
    static bool looksLikeUrl(const QString& userInput);
    static QString buildSearchUrl(const QString& query,
                                  const QString& searchProvider = QStringLiteral("google"));
    static QString resolve(const QString& userInput,
                           const QString& searchProvider = QStringLiteral("google"));
};

} // namespace os::shell
