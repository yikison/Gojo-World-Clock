float2 brazilBend(float u, bool night, thread float2 &axis);
// São Paulo, Ponte Estaiada. Same photo-space units and time as brazilScene.
float3 brWetBend(float2 q, float3 rgb, float wet, float t, bool night, bool dark,
                 bool dawn, bool eco) {
    // Inner approach to the X. Taper from the near carriageway to the arch.
    float2 d=q-(night ? float2(641.,279.) : float2(638.,299.));
    d.y*=night ? 1.39:1.21;
    float r=length(d)-(night ? 79.:78.);
    float depth=smoothstep(-75.,0.,d.y);
    float halfWidth=mix(3.1,night ? 16.:18.,depth);
    float toe=(night ? 635.:634.)+.24*(q.y-(night ? 221.:232.));
    float gap=min(abs(q.x-(night ? 579.6:574.7)),
                  abs(q.x-(night ? 570.5-.18*(q.y-204.):573.5-.27*(q.y-210.))));
    float road=smoothstep(0.,2.,min(halfWidth-abs(r),toe-q.x))*smoothstep(.5,1.5,gap);
    if (road<=0.) return rgb;

    // Damp asphalt, broken longitudinal glints between tyre tracks.
    float grain=field(float2(.57*r,.41*q.y),23.);
    float track=.5+.5*cos(1.38*r+.7*grain);
    float3 light=(dark ? float3(1.,.67,.29):float3(.69,.82,.95))*
                 (.038+.13*track)*(.35+.9*grain);
    // Project the actual lamp positions below their source. Match traffic
    // count, perspective, lane, time offsets and bridge-toe occlusion.
    if (!dark && !dawn) return mix(rgb,rgb*.81+light,road*wet);
    float run=t*(dawn ? 7.:dark && !night ? 11.:10.);
    for (int i=0;i<(eco ? 2:3);++i) {
        bool incoming=i==1;
        float age=fract(run+(i==0 ? .18:i==1 ? .59:.77));
        float z=incoming ? 1.-age:age;
        float u=z/(.72+.28*z);
        if (u>=.965) continue;
        float2 axis;
        float2 pos=brazilBend(u,night,axis);
        float lane=mix(night ? 5.2:4.9,1.66,smoothstep(.01,.76,u));
        float scale=mix(1.35,.50,smoothstep(-.11,.92,u))*(i==2 ? .94:1.);
        pos+=float2(-axis.y,axis.x)*(incoming ? -lane:lane)-axis*(scale*(incoming ? 4.45:4.));
        float2 delta=(q-pos)/scale;
        if (delta.y<0. || delta.y>21. || abs(delta.x)>9.) continue;
        float lateral=abs(delta.x+.09*delta.y*axis.x);
        float dx=(lateral-1.25)/(1.1+.13*delta.y);
        float streak=exp2(-dx*dx-.24*delta.y)*smoothstep(.2,2.,delta.y);
        float vis=(1.-smoothstep(.89,.96,u))*smoothstep(0.,5.,toe-pos.x);
        light+=(incoming ? float3(1.,.91,.67):float3(1.,.115,.035))*
               streak*vis*(dark ? .68:.27)*(.48+.85*grain);
    }
    return mix(rgb,rgb*.81+light,road*wet);
}

// Opposing periodic flows crossfade near calm instead of flipping phase
// when a forecast changes the sign of the east-west component.
float brFlow(float2 at, float travel, float drift) {
    if (drift>=.18) return field(at-float2(travel,0.),8.);
    if (drift<=-.18) return field(at+float2(travel,0.),8.);
    return mix(field(at+float2(travel,0.),8.),field(at-float2(travel,0.),8.),
               smoothstep(-.18,.18,drift));
}

float3 brazilWeather(float2 uv, float3 rgb, texture2d<float> photo,
                     constant Params &p, bool night, bool dark) {
    float rain=p.sz.x, snow=p.wx.z, fog=p.wx.y;
    float gust=max(p.sz.w,p.wx.w), drift=p.sz.z;
    float cloud=max(p.wx.x,max(rain,p.sz.y));
    float air=max(max(fog,snow),max(cloud,gust));
    if (air<=0.) return rgb;
    bool eco=p.city.w>.5;
    float t=fract(p.clock.x/120.);
    float2 plate=float2(1018.,night ? 276.:311.), q=uv*plate;
    float x=q.x, y=q.y, deck=night ? 202.:213.;
    float wet=rain*(1.58-.58*rain);
    float veil=max(fog,max(.84*rain,.75*snow));
    float u=(x-529.)/300.;
    float rail=deck+u*((night ? -.7:1.6)+4.1*u);

    if (y<rail) {
        // The two legs cross high up. Reserve the concrete and reduce
        // scattering through the fan of fine cables; never resample geometry.
        float legA=(night ? 603.:598.)+.209*y;
        float legB=(night ? 638.:636.)-.169*y;
        float edge=min(abs(x-legA)-(.056*y+5.),abs(x-legB)-(.032*y+4.));
        float stays=1.-smoothstep(.68*y+8.,.94*y+17.,abs(x-619.));
        float space=smoothstep(0.,6.,edge)*(1.-.67*stays);
        float2 at=float2((x-drift*.32*y)/145.,y/46.);
        float bank=brFlow(at,t*8.,drift);
        float vapor=eco ? bank:brFlow(float2(at.x*2.,y/19.+bank*1.6),t*24.,drift);
        // Low storm deck above the valley, lit haze below it. Fade before
        // the cross-deck and leave the taller near office blocks clearer.
        float sky=(1.-smoothstep(62.,152.,y))*(.82+.18*smoothstep(-3.,5.,edge));
        float bulk=.62*bank+.38*vapor;
        float shade=sky*(.19*cloud+.08*gust)*(.33+1.21*bulk);
        float gray=dot(rgb,float3(.24,.64,.12));
        rgb=mix(rgb,gray*float3(.86,.925,1.),shade*(night ? .56:1.24))*(1.-shade);
        float far=1.-smoothstep(48.,180.,abs(x-310.));
        float dist=smoothstep(54.,168.,y)*(1.-smoothstep(rail-26.,rail-4.,y));
        float haze=space*dist*(.30+.18*far)*(.52+.72*bank+.26*vapor);
        float3 mist=night ? float3(.175,.218,.30):dark ? float3(.46,.42,.46):
                    p.city.y==3. ? float3(.535,.554,.63):float3(.60,.67,.72);
        rgb=mix(rgb,mist,haze*max(veil,.17*gust));
    }
    // Warm scattering from real windows and road lights only.
    if (dark && veil>0. && y>88.) {
        float3 src=photo.sample(linearEdge,uv).rgb;
        float3 halo=src;
        if (!eco) {
            float2 off=float2(0.,2.5)/plate;
            halo=.5*src+.25*(photo.sample(linearEdge,uv+off).rgb+
                              photo.sample(linearEdge,uv-off).rgb);
        }
        float glow=smoothstep(.39,.92,halo.r)*smoothstep(.085,.43,halo.r-halo.b);
        rgb+=float3(1.,.56,.19)*glow*veil*smoothstep(88.,110.,y)*.31*(1.-rgb);
    }
    if (y<deck-9.) return saturate(rgb);

    if (wet>0. && x>522. && x<651. && y>deck+13.)
        rgb=brWetBend(q,rgb,wet,t,night,dark,p.city.y==3.,eco);

    // Pinheiros between the banks. Modulate existing reflections in place.
    if (x>413. && x<506. && y>deck+17.) {
        float top=night ? 222.+.19*(x-413.):232.+.259*(x-413.);
        float bottom=night ? min(268.,251.+.31*(x-413.)):min(290.,260.+.43*(x-413.));
        float water=smoothstep(0.,6.,min(min(y-top,bottom-y),min(x-413.,506.-x)));
        float chop=brFlow(float2(x*.095,y*.82),24.*t,drift);
        float power=water*max(gust,rain);
        rgb*=1.+power*(.48*chop-.29);
        rgb+=(dark ? float3(.99,.71,.38):float3(.75,.89,1.))*power*
             (.13*smoothstep(.62,.98,chop)+.035*rain);
    }
    if (x>397. && x<831. && abs(y-rail)<6.) {
        float span=smoothstep(397.,418.,x)*(1.-smoothstep(814.,831.,x));
        span*=smoothstep(14.,20.,abs(x-(night ? 641.:642.)))*
              smoothstep(8.,12.,abs(x-600.));
        float dy=y-rail;
        if (wet>0.) {
            float streak=1.-smoothstep(.1,1.55,abs(dy+.52));
            float3 lamp=photo.sample(linearEdge,uv-float2(0.,2.8/plate.y)).rgb;
            rgb+=lamp*streak*span*wet*(dark ? .34:.13)*(1.-rgb);
        }
        float ledge=1.-smoothstep(.18,1.48,abs(dy+3.55));
        rgb=mix(rgb,night ? float3(.62,.66,.75):float3(.86,.90,.94),span*snow*ledge*.72);
    }
    return saturate(rgb);
}
