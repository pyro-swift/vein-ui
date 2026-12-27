#include <stdint.h>
extern uint64_t ui_win_cpu_host_status(uint64_t);
extern uint64_t blood_ui_post_event(uint64_t,uint64_t,uint64_t,int64_t,int64_t);
uint64_t fixture_cpu_status(uint64_t h){return ui_win_cpu_host_status(h);}
uint64_t fixture_cpu_action_blocked(uint64_t h){return !blood_ui_post_event(h,3,0,10,10);}
