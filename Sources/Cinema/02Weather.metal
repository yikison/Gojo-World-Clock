// One drop per advected cell. Vary the centres, exposure, depth and
// inclination, but keep the stroke inside the cell throughout its flight.
float wxDrops(float2 pos,float seconds,float2 spacing,float steps,float seed,
              float tilt,float intensity,float radius,float span) {
    float2 z=float2(pos.x-tilt*pos.y,pos.y)/spacing;
    float lane=hash(float2(floor(z.x),seed));
    float cycles=round(120.*steps*(.85+.30*lane));
    z.y+=fract(29.*lane)-(seconds/120.)*cycles;
    float2 key=floor(z);
    key.y-=cycles*floor(key.y/cycles);
    float rnd=hash(key+seed);
    float active=smoothstep(rnd-.055,rnd+.055,intensity);
    if(active<=.0) return 0.;
    float2 r=float2(hash(key-seed*1.3),hash(key.yx+seed*3.13));
    float2 d=(fract(z)-.5-(r-.5)*float2(.78,.48))*spacing;
    float size=span*(.60+.40*fract(r.x*43.));
    float along=d.y/size;
    d.x+=d.y*(.045*(r.y-.5));
    float across=abs(d.x)/radius;
    float tail=smoothstep(-1.,.12,along)*(1.-smoothstep(.22,1.,along));
    return active*tail*(1.-smoothstep(.0,1.,across))*(.43+.57*fract(r.y*29.));
}

// Distance haze and cloud shadow. Room comes from each photo's skyline mask.
float3 wxLight(float2 uv,float3 rgb,constant Params &p,bool night,bool dark,float room) {
    float rain=p.sz.x,thunder=p.sz.y,wind=p.sz.z;
    float cloud=p.wx.x,fog=p.wx.y,snow=p.wx.z,storm=p.wx.w;
    float time=p.clock.x,phase=time/120.,x=uv.x,y=uv.y;
    float dir=wind<0. ? -1.:1.;
    float2 cloudUV=float2((x-.07*y)*8.-phase*dir*8.+p.clock.y,y*6.);
    float bank=field(cloudUV+23.,8.);
    if(p.city.w<.5)bank=.68*bank+.32*field(cloudUV*2.+8.,16.);
    bank=mix(.5,bank,smoothstep(.0,.14,abs(wind)));
    float Y=dot(rgb,float3(.24,.64,.12));
    float lights=night ? max(smoothstep(.17,.49,Y),smoothstep(.016,.105,rgb.r-rgb.b)):
                 dark ? smoothstep(.35,.74,Y)*smoothstep(.48,.62,y):0.;
    float sky=mix(1.-smoothstep(.31,.70,y),smoothstep(.0,1.,room),.12);
    float farPlane=1.-.91*smoothstep(.59,.905,y);
    float wet=smoothstep(.0,1.,rain);
    float overcast=saturate(max(cloud*.78,max(fog*.69,1.43*rain+.26*wet))+.16*storm);
    float3 cast=night ? float3(.64,.77,.96):float3(.76,.85,.94);
    float3 base=mix(rgb,Y*cast,overcast*(.45+.33*sky));
    float shadow=mix(.18,.34,sky)+.16*(.5-bank)*sky;
    base*=1.-shadow*overcast*(night ? .44:1.)*(1.-.55*snow);
    float vapor=field(float2((x-wind*y*.24)*17.-phase*dir*34.+p.clock.y,y*1.9),17.);
    vapor=mix(.5,vapor,smoothstep(0.,.14,abs(wind)));
    float veil=(.06*rain+.31*wet+.25*snow+.51*fog+.075*cloud*cloud+.065*storm)*farPlane*(.67+.49*vapor);
    if(p.city.y==3.)veil*=.78;
    float3 mist=night ? float3(.135,.192,.287):dark ? float3(.335,.371,.469):
                p.city.y==3. ? float3(.445,.481,.551):float3(.53,.612,.68);
    mist*=.83+.26*smoothstep(.1,.7,y)+.29*(bank-.50)+.17*snow;
    base=mix(base,mist,min(.72,veil));
    rgb=mix(base,rgb,lights*.96);

    // Broad, isolated pulses, on different clocks per city. No full-screen flash.
    if(thunder>0. && p.city.w<.5 && y<.55 && room>.001) {
        float t=fract(phase+p.clock.y*.093)*120.;
        float pulse=soft(t,4.1,5.65,.69)+.67*soft(t,37.4,39.1,.8)
                   +.86*soft(t,78.0,79.4,.62)+.65*soft(t,107.2,109.,.89);
        float center=(t>25. && t<55.) || t>95. ? .453:(p.city.x==2. ? .884:.67);
        float2 d=(uv-float2(center,.205))*float2(7.3,4.4);
        float lobes=field(float2(x*31.+phase*31.,y*14.),31.);
        float glow=exp(-dot(d,d))*(.06+bank+.47*lobes)*(1.-smoothstep(.29,.52,y))*smoothstep(0.,.56,room);
        rgb+=pulse*thunder*glow*(night ? .246:.118)*float3(.74,.82,1.);
    }
    return saturate(rgb);
}

// Whole cell traversals keep the same falling flakes at the two-minute seam.
// The signed shear advects flakes rather than shaking their entire grid.
float wxFlakes(float2 pt,float phase,float spacing,float speed,float seed,
               float tilt,float snow,float radius) {
    float2 z=float2(pt.x-tilt*pt.y,pt.y)/spacing;
    float lane=hash(float2(floor(z.x),seed));
    float count=round(120.*speed*(.83+.34*lane));
    z.y+=lane*17.-phase*count;
    float2 key=floor(z);
    key.y-=count*floor(key.y/count);
    float rnd=hash(key+seed);
    float active=smoothstep(rnd-.06,rnd+.06,snow);
    if(active<=0.)return 0.;
    float2 jitter=float2(hash(key-seed),hash(key.yx+seed*4.));
    float2 d=fract(z)-.5-(jitter-.5)*float2(.49,.56);
    d.x+=.118*sin(tau*(phase*(13.+round(13.*lane))+jitter.y));
    d*=spacing;
    d.y*=.90-.23*abs(tilt);
    float r=radius*(.55+.45*fract(jitter.x*11.));
    return active*(1.-smoothstep(.03,r,length(d)))*(.57+.43*jitter.y);
}

float3 wxParticles(float2 tileUV,float3 rgb,constant Params &p,bool night,bool dark) {
    float2 uv=p.crop.xy+tileUV*p.crop.zw;
    float rain=p.sz.x,snow=p.wx.z;
    if(max(rain,snow)<.001)return rgb;
    float time=p.clock.x,phase=time/120.,wind=p.sz.z,strength=max(p.sz.w,p.wx.w);
    float gust=.5+.32*sin(phase*tau*29.-uv.x*5.*wind)+.18*sin(phase*tau*47.+1.);
    float tilt=wind*(.64+strength*(.12+.23*gust));
    float zoom=clamp(sqrt(p.tile.x/(p.crop.z*400.)),.9,1.68);
    // Anchor the particle lattice to the full photographic crop. Sliding
    // the viewport cannot move rain relative to a stationary shoreline.
    float2 pt=(uv-.5)*p.tile.xy/(zoom*p.crop.zw)+float2(p.clock.y*17.,0.);
    if(snow>.001) {
        float flakes=.47*wxFlakes(pt,phase,10.,1.34,41.,tilt,snow,1.12);
        flakes+=.80*wxFlakes(pt,phase,19.,1.51,28.,tilt*1.12,snow,1.83);
        if(p.city.w<.5)flakes+=wxFlakes(pt,phase,36.,1.76,72.,tilt*1.3,snow*.8,2.75);
        rgb=mix(rgb,float3(.90,.95,1.),saturate(flakes)*smoothstep(0.,.2,snow)*(night ? .74:.92));
    }
    if(rain<=.001)return rgb;
    float wet=smoothstep(.0,1.,rain);
    float vapor=field(float2((uv.x-tilt*uv.y*.27)*17.-phase*(wind<0. ? -34.:34.),uv.y*2.),17.);
    float canopy=smoothstep(.68,.88,uv.y);
    float flux=saturate(rain*(.78+.37*vapor)*mix(1.39,1.,smoothstep(.25,.85,rain)));
    float drops=.67*wxDrops(pt,time,float2(10.,30.),6.,17.,tilt*.93,flux,.79,5.7);
    drops+=wxDrops(pt,time,float2(19.,53.),7.,43.,tilt*1.11,flux*.82,1.04,11.6);
    if(p.city.w<.5) {
        drops+=.37*wxDrops(pt,time,float2(6.7,16.),6.,3.,tilt*.82,flux,.64,3.4)*(1.-.78*canopy);
        drops+=.75*wxDrops(pt,time,float2(36.,76.),8.,88.,tilt*1.17,flux*.61,1.32,17.4);
    }
    // Sky-lit streaks read dark against cloud, cool against glass and trees.
    float value=dot(rgb,float3(.24,.64,.12));
    float light=night ? .44:dark ? .56:.91;
    float contrast=mix(light-value,-.28,smoothstep(.46,.65,value));
    float opacity=(night ? .46:mix(.58,.51,wet))*smoothstep(.0,.17,rain);
    rgb+=drops*opacity*contrast*float3(.86,.95,1.);
    return saturate(rgb);
}

