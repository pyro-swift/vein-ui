#ifndef VEIN_LINUX_PROCESS_MEMORY_H
#define VEIN_LINUX_PROCESS_MEMORY_H
#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>

// Only this fixture process. Private means resident Private_Clean + Private_Dirty.
// A missing rollup or incomplete sample stays explicitly unavailable.
static inline void process_memory(const char *phase) {
    FILE *fp = fopen("/proc/self/smaps_rollup", "r");
    unsigned long long rss = 0, clean = 0, dirty = 0;
    unsigned seen = 0;
    if (fp) {
        char line[512];
        while (fgets(line, sizeof(line), fp)) {
            if (sscanf(line, "Rss: %llu kB", &rss) == 1) seen |= 1;
            if (sscanf(line, "Private_Clean: %llu kB", &clean) == 1) seen |= 2;
            if (sscanf(line, "Private_Dirty: %llu kB", &dirty) == 1) seen |= 4;
        }
        if (ferror(fp)) seen = 0;
        fclose(fp);
    }
    fprintf(stderr, "PROCESS_MEMORY_JSON {\"phase\":\"%s\",", phase);
    if (seen == 7 && rss && clean <= rss && dirty <= rss-clean)
        fprintf(stderr, "\"rss_kib\":%llu,\"private_kib\":%llu}\n", rss, clean+dirty);
    else
        fprintf(stderr, "\"rss_kib\":null,\"private_kib\":null}\n");
}
#endif
