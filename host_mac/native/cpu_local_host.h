/* Private opt-in native fixture API. No public Blood WindowHost/Runner change. */
#ifndef VEIN_CPU_LOCAL_HOST_H
#define VEIN_CPU_LOCAL_HOST_H
#include "cpu_local_authority.h"
#include "ui_abi.h"
uint64_t blood_mac_cpu_local_open(uint64_t w,uint64_t h,const uint8_t *title,uint64_t title_len,uint64_t fixture_window);
uint64_t blood_mac_cpu_local_present(uint64_t host,CpuLocalStamp stamp,uint64_t observation,
    const QuadInst *quads,uint64_t quad_count,const TextRun *runs,uint64_t run_count,
    const uint8_t *text,uint64_t text_len,CpuLocalFrame *accepted);
enum {
    CPU_LOCAL_VIS_REQUESTED=1u, CPU_LOCAL_VIS_VISIBLE=2u, CPU_LOCAL_VIS_KEY=4u,
    CPU_LOCAL_VIS_ACTIVE=8u, CPU_LOCAL_VIS_OCCLUSION=16u, CPU_LOCAL_VIS_NOT_MINI=32u,
    CPU_LOCAL_VIS_READY=63u
};
uint64_t blood_mac_cpu_local_visibility(uint64_t host); // exact own native flags only
uint64_t blood_mac_cpu_local_register_key(uint64_t host,const void *fixture_event);
uint64_t blood_mac_cpu_local_take(uint64_t host,const CpuLocalFrame *live);
#endif
