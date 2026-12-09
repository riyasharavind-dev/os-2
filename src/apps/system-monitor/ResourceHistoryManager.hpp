#pragma once

#include <QVariantList>
#include <QVector>

namespace os::sysmon {

struct ResourceSample {
    double cpuPercent = 0.0;
    double ramPercent = 0.0;
    double swapPercent = 0.0;
    double diskReadKBps = 0.0;
    double diskWriteKBps = 0.0;
    double netDownKBps = 0.0;
    double netUpKBps = 0.0;
    qint64 timestampMs = 0;
};

class ResourceHistoryManager {
public:
    explicit ResourceHistoryManager(int maxSamples = 120);

    void setMaxSamples(int maxSamples);
    int maxSamples() const { return maxSamples_; }

    void setPaused(bool paused) { paused_ = paused; }
    bool isPaused() const { return paused_; }

    void addSample(const ResourceSample& sample);
    void clear();
    int count() const { return samples_.size(); }

    QVariantList cpuSeries() const;
    QVariantList ramSeries() const;
    QVariantList swapSeries() const;
    QVariantList diskReadSeries() const;
    QVariantList diskWriteSeries() const;
    QVariantList netDownSeries() const;
    QVariantList netUpSeries() const;

private:
    int maxSamples_;
    bool paused_ = false;
    QVector<ResourceSample> samples_;
};

} // namespace os::sysmon
