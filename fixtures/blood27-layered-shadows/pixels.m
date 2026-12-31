#import <Foundation/Foundation.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include "pkg/ui/mac/ui_abi.h"
enum { W=144, H=112, Srgb=128, Outer=6, Inset=7 };
static float decode(int x) {
    float v=x/255.0f; return v<=.04045f?v/12.92f:powf((v+.055f)/1.055f,2.4f);
}
static QuadInst quad(float x,float y,float w,float h,float radius, int r,int g,int b,float a,uint32_t kind) {
    QuadInst q={0};
    q.rect=(blood_f32x4){x,y,w,h};
    q.radii=(blood_f16x4){radius,radius,radius,radius};
    q.fill=(blood_f16x4){decode(r)*a,decode(g)*a,decode(b)*a,a};
    q.kind=kind; q.flags=Srgb; return q;
}
static QuadInst layer(int kind,float dx,float dy,float blur,float spread,int r,int g,int b,float a) {
    QuadInst q=quad(42,32,60,48,8,r,g,b,a,kind);
    q.shadow=(blood_f16x4){blur,dx,dy,spread};
    return q;
}
static bool render(UiMetal*m,QuadInst*q,int n,uint8_t*p,int scale) {
    size_t count=W*H*4u*scale*scale;
    return ui_metal_render(m,q,n,NULL,0,NULL,0,NULL,0,NULL,0,false,0) && ui_metal_read_pixels(m,p,count)==count;
}
static uint8_t *pixel(uint8_t*p,int x,int y,int s) { return p+((y*s)*W*s+x*s)*4; }
static bool near(uint8_t*p,int x,int y,int s,int r,int g,int b,int tol) {
    const uint8_t*a=pixel(p,x,y,s);
    if(abs(a[2]-r)>tol||abs(a[1]-g)>tol||abs(a[0]-b)>tol||a[3]!=255) {
        fprintf(stderr,"pixel %d,%d @%d: %u %u %u %u expected %d %d %d\n",x,y,s,a[2],a[1],a[0],a[3],r,g,b);return false;
    }return true;
}
// Independent high-resolution finite rounded shape integral: midpoint pixel-free
// integration, not the shader's rectangle-minus-corners decomposition.
static double mass(double px,double py,double h,double v,double radius,double sigma) {
    double total=0, step=.125;
    for(double y=-v+step/2;y<v;y+=step) {
        double dy=fmax(0,fabs(y)-(v-radius));
        double edge=h-radius+sqrt(fmax(0,radius*radius-dy*dy));
        double xmass=.5*(erf((edge-px)/(sqrt(2)*sigma))-erf((-edge-px)/(sqrt(2)*sigma)));
        total+=xmass*exp(-.5*pow((y-py)/sigma,2))*step/(sqrt(2*M_PI)*sigma);
    }
    return total;
}
static bool test(int s) {
    UiMetal*m=ui_metal_create(NULL,W,H,s,true);
    if(!m)return false;
    uint8_t*p=malloc(W*H*4u*s*s);if(!p)return false;
    QuadInst bg=quad(0,0,W,H,0,100,100,100,1,0);
    QuadInst q[]={bg,layer(Outer,4,0,0,3,200,0,0,.5),layer(Outer,4,0,0,3,0,200,0,.5),quad(42,32,60,48,8,80,80,80,1,0),layer(Inset,0,0,0,1,255,255,255,.2)};
    if(!render(m,q,5,p,s) || !near(p,105,55,s,75,125,25,1) ||
        !near(p,65,33,s,80,80,80,1) || !near(p,65,32,s,115,115,115,1) ||
        !near(p,65,45,s,80,80,80,1) || !near(p,30,50,s,100,100,100,1))return false;
    // Each layer owns a one-point stripe. Omitting any instance or reversing
    // either range changes a sample, even when the front layers are opaque.
    enum { outside=32, inside=16 };
    QuadInst rings[2+outside+inside];
    int n=0;
    rings[n++]=bg;
    for (int i=outside;i>0;--i) rings[n++]=layer(Outer,0,0,0,i,7*i,0,255-7*i,1);
    rings[n++]=q[3];
    for (int i=inside;i>0;--i) rings[n++]=layer(Inset,0,0,0,i,0,13*i,255-13*i,1);
    if(!render(m,rings,n,p,s))return false;
    for(int i=1;i<=outside;++i)if(!near(p,42-i,55,s,7*i,0,255-7*i,1))return false;
    for(int i=1;i<=inside;++i)if(!near(p,41+i,55,s,0,13*i,255-13*i,1))return false;
    // Outer masks must not darken a transparent caster interior.
    q[1]=layer(Outer,0,0,20,0,0,0,0,.8);
    if(!render(m,q,2,p,s)||!near(p,65,45,s,100,100,100,0))return false;
    // Wide finite caster: compare multiple exterior samples to independent integration.
    q[1]=layer(Outer,4,6,80,0,0,0,0,.8);
    if(!render(m,q,2,p,s))return false;
    const int samples[][2]={{72,91},{108,79},{30,27},{128,55},{72,8}};
    for(size_t k=0;k<sizeof(samples)/sizeof(samples[0]);k++){
        int x=samples[k][0],y=samples[k][1];
        double cov=mass(x+.5/s-76,y+.5/s-62,30,24,8,40);
        int expected=(int)round(100*(1-.8*cov));
        if(!near(p,x,y,s,expected,expected,expected,1))return false;
    }
    // Signed negative spread and x/y offset; no shadow under the caster.
    q[1]=layer(Outer,8,4,0,-4,0,0,0,1);
    if(!render(m,q,2,p,s)||!near(p,103,55,s,0,0,0,0)||!near(p,108,55,s,100,100,100,0))return false;
    // General blurred inset: compare the inner hole against the same
    // independent Gaussian reference, and ensure no outside pixels change.
    q[1]=layer(Inset,4,6,20,2,0,0,0,.5);
    if(!render(m,q,2,p,s)||!near(p,38,55,s,100,100,100,0))return false;
    double hole=mass(45+.5/s-76,52+.5/s-62,28,22,6,10);
    int expected=(int)round(100*(1-.5*(1-hole)));
    if(!near(p,45,52,s,expected,expected,expected,1))return false;
    free(p);ui_metal_destroy(m);return true;
}
int main(void){@autoreleasepool {
    if(!test(1)||!test(2))return 1;
    puts("layered_shadow=ok order=ok finite_caster=ok inset=ok dpr=1,2 stripes=48");
    return 0;
}}
