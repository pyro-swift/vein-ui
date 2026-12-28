#include <stdint.h>
#include "../pkg/ui/mac/ui_abi.h"
extern uint64_t fixture_submits, fixture_draws;
extern uint64_t blood_mac_cpu_raster_status(uint64_t, uint64_t *, uint64_t);
extern uint64_t blood_mac_cpu_memory_status(uint64_t, uint64_t *, uint64_t);
extern uint64_t blood_mac_cpu_raster_pixel(uint64_t, uint64_t, uint64_t);

uint64_t fixture_cpu_metric(uint64_t host, uint64_t index) {
    uint64_t r[9], m[6];
    if (blood_mac_cpu_raster_status(host,r,9)!=9 || blood_mac_cpu_memory_status(host,m,6)!=6)
        return UINT64_MAX;
    if (index == 0) return m[3];
    if (index == 1) return r[0];
    if (index == 2) return r[2];
    if (index == 3) return r[8];
    if (index == 5) return fixture_submits;
    if (index == 6) return fixture_draws;
    if (index == 7) {
        // Refuse unsupported glass, then force the same valid content to recover.
        QuadInst bad={.kind=2};
        uint64_t refused=r[1];
        return !blood_ui_present_frame(host,&bad,1,NULL,0,NULL,0,NULL,0,NULL,0,
            NULL,0,NULL,0,NULL,0,2,0) && blood_mac_cpu_raster_status(host,r,9)==9
            && r[1]==refused+1;
    }
    // Read actual retained pixels outside measured updates.
    uint64_t hash=0;
    for(uint64_t y=0;y<r[6];y++)
        for(uint64_t x=0;x<r[5];x++)
            hash=hash*131+blood_mac_cpu_raster_pixel(host,x,y);
    return hash;
}
