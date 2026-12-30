// Sao Paulo. Geometry is measured in the two original plates, after camera unprojection.
float brazilBox(float2 q, float2 extent, float radius, float aa) {
    float2 d=abs(q)-extent+radius;
    float sd=length(max(d,0.))+min(max(d.x,d.y),0.)-radius;
    return 1.-smoothstep(-aa,aa,sd);
}

// Draw in road coordinates. The contact patch follows the lane; the cabin is
// raised in the image, so its roof, glass and the visible side remain distinct.
float3 brazilCar(float3 bg, float2 delta, float2 direction, float size, float cover,
                 int model, float light, bool headlights, float aa) {
    float extent=7.0*size+1.;
    if (cover<.005 || any(abs(delta)>extent)) return bg;
    float2 axis=normalize(direction), side=float2(-axis.y,axis.x);
    float2 q=float2(dot(delta,axis),dot(delta,side))/size;
    float width=model==1 ? 2.28:2.05;
    float length=(model==1 ? 5.23:4.65)*(1.-.17*abs(axis.y));
    float2 up=float2(-axis.y,-side.y);
    float2 chassis=q-up*.54;
    float taper=smoothstep(length*.45,length,abs(chassis.x));
    chassis.y*=1.+.19*taper;
    float2 roof=q-up*1.12;
    float blur=clamp(aa/size+.095,.32,.77);
    float shadow=brazilBox(q-float2(-.33,.29),float2(length+.49,width+.46),.9,blur+.47);
    float lower=brazilBox(q,float2(length,width),.62,blur);
    float shell=brazilBox(chassis,float2(length,width),.85,blur);
    float cabin=brazilBox(roof-float2(-.48,0.),float2(length*.66,width*.81),.71,blur);
    float top=brazilBox(roof-float2(-.60,0.),float2(length*.38,width*.72),.60,blur);
    float3 paint=model==0 ? float3(.71,.74,.75):(model==1 ? float3(.83,.85,.83):float3(.27,.38,.54));
    float3 glass=float3(.095,.15,.21);
    float3 shade=paint*mix(.87,.55,light);
    shade*=.94+.15*dot(chassis,up)/width;
    shade+=float3(.085,.067,.043)*light;
    glass+=float3(.086,.115,.123)*smoothstep(-.45,2.4,roof.x);
    float3 fascia=shade*.44+float3(.025);
    float3 car=bg*(1.-.46*shadow);
    float2 tyre=float2(abs(q.x)-length*.61,abs(q.y)-width*.93);
    car*=1.-.77*brazilBox(tyre,float2(.86,.36),.18,blur);
    car=mix(car,fascia,lower*.96);
    car=mix(car,shade*.84,shell*.98);
    float hood=brazilBox(chassis-float2(length*.75,0.),float2(.65,width*.74),.38,blur);
    car+=shade*.16*hood;
    car=mix(car,glass*mix(1.,.75,light),cabin);
    car=mix(car,shade*(1.+.07*roof.y/width),top);
    float seam=brazilBox(roof-float2(-.54,0.),float2(length*.41,width*.83),.29,blur);
    car=mix(car,shade*.56,.35*max(0.,seam-top));
    if (light>.01) {
        float end=headlights ? length*.86:-length*.87;
        float2 lamp=float2(chassis.x-end,abs(chassis.y)-width*.67);
        float cores=brazilBox(lamp,float2(.43,.40),.15,blur);
        float halo=brazilBox(lamp,float2(.76,.66),.36,blur+.20);
        float3 color=headlights ? float3(.96,.89,.68):float3(.91,.21,.13);
        car=mix(car,color,light*(.19*halo+.78*cores));
    }
    return mix(bg,car,cover*.91);
}

float2 brazilBend(float u, bool night, thread float2 &axis) {
    float2 a=night ? float2(565.,289.):float2(568.,323.);
    float2 b=night ? float2(549.,244.):float2(541.,259.);
    float2 c=night ? float2(594.,228.):float2(591.,240.);
    float2 d=night ? float2(649.,221.6):float2(649.,234.5);
    float2 ab=mix(a,b,u), bc=mix(b,c,u), cd=mix(c,d,u);
    float2 l=mix(ab,bc,u), r=mix(bc,cd,u);
    axis=normalize(r-l);
    return mix(l,r,u);
}

float brazilFlyoverY(float x, bool night) {
    float u=(x-830.)/186.;
    return night ? 211.49+u*(63.91+u*(-48.48+22.27*u))
                 : 223.03+u*(74.48+u*(-56.07+21.85*u));
}

float3 brazilScene(float2 uv, float3 rgb, float3 raw, texture2d<float> photo,
                   texture2d<float> sky, texture2d<float> fleet, constant Params &p,
                   float phase, float wind, bool night, bool dark) {
    float2 plate=float2(1018.,night ? 276.:311.),q=uv*plate;
    float x=q.x,y=q.y;
    rgb=saturate(rgb);
    if (x<397. || x>1018. || y<(night ? 194.:204.) || uv.y>1.) return rgb;
    bool dawn=p.city.y==3.,dusk=dark && !night,eco=p.city.w>.5;
    float t=fract(phase),scale=clamp(p.tile.x/(p.crop.z*plate.x),.28,2.2);
    float aa=.32/scale;
    float light=night ? 1.:dusk ? .78:dawn ? .27:0.;
    // Reflections between the banks and beneath the tower. Inset sampling
    // keeps bright railings, the shadow under the ramp and trees on land.
    bool river=x>413. && x<506.,foot=x>606. && x<672. && y>(night ? 258.:274.);
    if ((river || foot) && y>(night ? 222.:231.)) {
        float s=x-413.;
        float top=night ? 222.+.19*s:232.+.259*s;
        float bottom=night ? min(268.,251.+.31*s):min(290.,260.+.43*s);
        if (foot) {
            top=(night ? 258.:274.)+.183*abs(x-630.);
            bottom=plate.y-1.;
        }
        float edge=min(min(y-top,bottom-y),river ? min(x-413.,506.-x):min(x-606.,672.-x));
        if (edge<1.4) return rgb;
        float depth=saturate((y-top)/(bottom-top));
        float clock=t*(dawn ? 5.:dusk ? 10.:8.);
        float n=field(float2(x*.069-clock*6.,y*.51),6.);
        float w=sin(tau*clock*3.+y*1.64+x*.054+n*3.3);
        float chop=sin(tau*clock*5.-y*2.32+x*.12+n);
        float strength=(.52+.56*wind)*(.67+.33*depth);
        float2 shift=float2(1.74*w+.62*chop,1.23*chop+.62*w)*strength;
        shift=clamp(shift,-.54*edge,.54*edge)/plate;
        float3 reflected=photo.sample(linearEdge,uv+shift).rgb;
        if (!eco) reflected=mix(reflected,photo.sample(linearEdge,uv-shift*.74).rgb,.23);
        float glint=smoothstep(.60,1.2,w*.74+chop*.46);
        reflected*=1.+strength*(.14*w+.13*glint);
        reflected+=(dark ? float3(1.,.58,.19):float3(.79,.9,1.))*glint*(.032+.11*raw.r);
        float mask=smoothstep(1.4,foot && night ? 5.:8.5,edge)*(eco ? .57:.85);
        if (river) mask*=soft(x,413.,506.,15.);
        return saturate(mix(rgb,reflected,mask));
    }
    if (x>522. && x<651. && y>(night ? 216.:229.)) {
        // Foreground pylon toe and thin stays cross the deck at different
        // positions in the plates. Cover is evaluated per pixel on the car.
        float toe=(night ? 635.:634.)+.24*(y-(night ? 221.:232.));
        float mast=night ? 579.6:574.7;
        float stay=night ? 570.5-.18*(y-204.):573.5-.27*(y-210.);
        float pole=min(abs(x-mast),abs(x-stay));
        float cover=(1.-smoothstep(toe-1.2,toe+.2,x))*smoothstep(.55,1.42,pole);
        // Do not cross the outer parapet as the two lanes converge.
        float radial=x-(night ? 631.:628.);
        float edge=(night ? 220.:232.)+.0036*min(0.,radial)*min(0.,radial);
        cover*=smoothstep(-1.2,.45,y-edge);
        float run=t*(dawn ? 7.:dusk ? 11.:10.);
        for (int i=0;i<(eco ? 2:3);i++) {
            bool toward=(i&1)!=0;
            float age=fract(run+(i==0 ? .18:i==1 ? .59:.77));
            float z=toward ? 1.-age:age;
            float u=z/(.72+.28*z);
            if (u>.965) continue;
            float2 axis;
            float2 center=brazilBend(u,night,axis);
            float2 side=float2(-axis.y,axis.x);
            float lane=mix(night ? 5.2:4.9,1.66,smoothstep(.01,.76,u));
            center+=side*(toward ? -lane:lane);
            float size=mix(1.35,.50,smoothstep(-.11,.92,u))*(i==2 ? .94:1.);
            // The close entrance is beyond the bottom of the image. Fade the
            // distant end behind the toe, letting the silhouette disappear edge-first.
            float vis=cover*(1.-smoothstep(.92,.965,u));
            rgb=brazilCar(rgb,q-center,axis*(toward ? -1.:1.),size,vis,
                          i,light,toward,aa);
        }
    }
    // Right ramp bends and then opens up towards the right foreground.
    if (!eco && x>832. && y>(night ? 205.:217.)) {
        float dy=y-brazilFlyoverY(x,night);
        if (dy < -7. || dy > 1.6) return rgb;
        float cover=soft(dy,-7.,1.1,.85)*smoothstep(832.,849.,x);
        float run=t*(dawn ? 5.:dusk ? 8.:7.)+.42;
        for (int i=0;i<2;i++) {
            float age=fract(run+float(i)*.57);
            float u=age/(1.55-.55*age),cx=833.+195.*u;
            if (abs(cx-x)>12.) continue;
            float2 center=float2(cx,brazilFlyoverY(cx,night)-1.8);
            float2 axis=float2(2.,brazilFlyoverY(cx+1.,night)-brazilFlyoverY(cx-1.,night));
            rgb=brazilCar(rgb,q-center,axis,mix(.52,1.03,u),cover,i,light,true,aa);
        }
        return rgb;
    }
    // Distant cross-deck. Subpixel windows and attached lights naturally
    // resolve to a smaller silhouette here; tower legs and poles cut it.
    if (!eco && x<831.) {
        float u=(x-529.)/300.;
        float rail=(night ? 202.:213.)+u*((night ? -.7:1.6)+4.1*u);
        float dy=y-rail;
        if (abs(dy)>5.) return rgb;
        float cover=soft(x,397.,831.,15.)*soft(dy,-4.4,1.15,.82);
        cover*=1.-soft(x,night ? 624.:629.,night ? 659.:654.,1.1);
        cover*=1.-soft(x,night ? 589.:592.,night ? 607.:608.,1.1);
        float pole=min(abs(x-(night ? 579.5:574.7)),abs(x-(night ? 525.:519.)));
        cover*=smoothstep(.46,1.35,pole);
        for (int i=0;i<3;i++) {
            float age=fract(t*(dawn ? 5.:dusk ? 7.:6.)+float(i)*.333+.14);
            float cx=385.+459.*age;
            if (abs(x-cx)>9.) continue;
            float v=(cx-529.)/300.;
            float slope=((night ? -.7:1.6)+8.2*v)/300.;
            rgb=brazilCar(rgb,float2(x-cx,dy+1.05+slope*(x-cx)),float2(1.,slope),
                          .53,cover,i,light,false,aa);
        }
    }
    return rgb;
}
