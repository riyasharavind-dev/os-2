#include "ResourceHistoryManager.hpp"

namespace os::sysmon {

ResourceHistoryManager::ResourceHistoryManager(int maxSamples)
    : maxSamples_(qBound(10, maxSamples, 600)) {}

void ResourceHistoryManager::setMaxSamples(int maxSamples) {
    maxSamples_ = qBound(10, maxSamples, 600);
    while (samples_.size() > maxSamples_) {
        samples_.removeFirst();
    }
}

void ResourceHistoryManager::addSample(const ResourceSample& sample) {
    if (paused_) {
        return;
    }
    samples_.append(sample);
    while (samples_.size() > maxSamples_) {
        samples_.removeFirst();
    }
}

void ResourceHistoryManager::clear() {
    samples_.clear();
}

QVariantList ResourceHistoryManager::cpuSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.cpuPercent);
    return out;
}

QVariantList ResourceHistoryManager::ramSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.ramPercent);
    return out;
}

QVariantList ResourceHistoryManager::swapSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.swapPercent);
    return out;
}

QVariantList ResourceHistoryManager::diskReadSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.diskReadKBps);
    return out;
}

QVariantList ResourceHistoryManager::diskWriteSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.diskWriteKBps);
    return out;
}

QVariantList ResourceHistoryManager::netDownSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.netDownKBps);
    return out;
}

QVariantList ResourceHistoryManager::netUpSeries() const {
    QVariantList out;
    out.reserve(samples_.size());
    for (const auto& s : samples_) out.append(s.netUpKBps);
    return out;
}

} // namespace os::sysmon
