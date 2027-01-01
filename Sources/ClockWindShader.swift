#if !BASIC
// The base photo and text stay in AppKit. This shader returns premultiplied
// light only over sky, exposed water, foliage, and selected lights.
let windShader = """
#include <metal_stdlib>
using namespace metal;
constexpr sampler linearEdge(coord::normalized,address::clamp_to_edge,filter::linear);
constexpr sampler captionPixel(coord::normalized,address::clamp_to_edge,filter::nearest);
constant float tau=6.28318530718;

struct Params {
    float4 screen, crop, clock, water, city, sun, tile, cinema, breeze;
    float4 event[12];
    float4 sz, wx; // rain, lightning, crosswind, gust / cloud, fog, snow, verified local cyclone
};
struct Vertex {float4 position [[position]];float2 uv [[center_no_perspective]];float2 st;};
vertex Vertex clockQuad(uint id [[vertex_id]],constant Params &p [[buffer(0)]]) {
    float2 uv=float2(id&1,id>>1);
    float2 xy=p.screen.xy+uv*p.screen.zw;
    return {float4(xy*float2(2,-2)+float2(-1,1),0,1),uv,p.crop.xy+uv*p.crop.zw};
}

float hash(float2 p) {
    float3 q=fract(p.xyx*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
// Periodic only along the wind axis. Neighbouring cells interpolate with
// zero slope at the seam, so the two-minute wrap doesn't reverse or jump.
float field(float2 p,float cells) {
    float2 a=floor(p),b=fract(p);b=b*b*(3.-2.*b);
    a.x-=cells*floor(a.x/cells);
    float x=a.x+1.>=cells ? 0.:a.x+1.;
    return mix(mix(hash(a),hash(float2(x,a.y)),b.x),
               mix(hash(a+float2(0,1)),hash(float2(x,a.y+1)),b.x),b.y);
}
float soft(float x,float a,float b,float d) {
    return smoothstep(a,a+d,x)*(1.-smoothstep(b-d,b,x));
}

// Cache the broad sky illumination and the distance to fixed silhouettes.
// Alpha limits travel, not opacity: a slowed cloud still has one sharp edge.
kernel void separate(texture2d<float> photo [[texture(0)]],
                     texture2d<float,access::write> result [[texture(1)]],
                     constant float *roof [[buffer(0)]],uint2 id [[thread_position_in_grid]]) {
    float2 uv=(float2(id)+.5)/float2(512.,200.);
    if(uv.y>=roof[id.x]) {result.write(float4(0.),id);return;}
    float room=min(uv.x,1.-uv.x);
    float3 sum=0.;
    float weight=0.;
    for(int i=-60;i<=60;i++) {
        int x=clamp(int(id.x)+i,0,511);
        float dx=float(i)/512.;
        float gap=roof[x]-uv.y;
        float2 at=float2((x+.5)/512.,uv.y);
        float3 c=photo.sample(linearEdge,at,level(0)).rgb;
        // Preserve a photographed warm solar disc even without an overlay.
        float sun=smoothstep(.9,.99,c.r)*smoothstep(.14,.43,c.r-c.b);
        room=min(room,abs(dx)+max(0.,gap-.010)*.50*(1.-sun));
        float w=smoothstep(.0,.032,gap)*(1.-sun)*exp(-.00042*float(i*i));
        sum+=w*c;
        weight+=w;
    }
    result.write(float4(sum/max(weight,.001),smoothstep(.004,.115,room)),id);
}

// Transport full-resolution colour in plate space. Only broad changes of
// illumination stay in place, so no clipped detail or outline is left behind.
float3 cloudSample(texture2d<float> photo,texture2d<float> sky,float2 uv,float3 light) {
    float3 source=photo.sample(linearEdge,uv).rgb;
    float3 ambient=sky.sample(linearEdge,float2(uv.x,uv.y/.64)).rgb;
    return source+clamp(light-ambient,-.075,.075)*.60;
}
float3 cloudLayer(texture2d<float> photo,texture2d<float> sky,float2 uv,float4 here,
                  float phase,float wind,float seed,bool night,float4 flow) {
    // Perspective within a single deck. Far banks advance less than overhead
    // wisps. The projected wind has no oscillating vertical component.
    float depth=mix(1.,.47,smoothstep(.04,.51,uv.y));
    float speed=(.072+.039*wind)*mix(.94,1.08,saturate(flow.y-1.));
    float travel=flow.x*speed*depth*here.a*(night ? .66:1.);
    // Clouds dissipate and reform at staggered positions. Both sides of the
    // 120 s boundary sample the same point with the same forward velocity.
    float turnover=.5+.20*sin(12.*uv.x+3.*uv.y+seed);
    float blend=smoothstep(turnover-.085,turnover+.085,phase);
    float2 from=uv-float2(travel*phase,0.);
    float2 next=uv+float2(travel*(1.-phase),0.);
    if(blend<=0.)return cloudSample(photo,sky,from,here.rgb);
    if(blend>=1.)return cloudSample(photo,sky,next,here.rgb);
    return mix(cloudSample(photo,sky,from,here.rgb),cloudSample(photo,sky,next,here.rgb),blend);
}

// Wave phase is periodic, with a perspective-dependent wavelength. The
// reflected colour is sampled from this very patch of water, not white dots.
float3 waterColour(texture2d<float> photo,float2 uv,float2 w,float phase,float wind,float seed,bool night,bool bay,texture2d<float> shore,bool measured) {
    float d=clamp(w.y,0.,1.);
    float2 p=float2(uv.x,log(1.+d*3.));
    float t=phase*tau;
    float gust=field(float2(6.*(uv.x-phase*4.),d*4.+seed),6.);
    float a=field(float2((p.x-phase*2.)*48.,p.y*44.+seed+sin(t*34.+p.x*11.)*.48),48.);
    float b=field(float2((p.x+phase)*98.,p.y*87.-.83*sin(t*52.+p.x*18.)),98.);
    float chop=sin(p.y*246.+t*82.+8.*a+11.*b);
    float slope=(a-.5)*1.55+(b-.5)*.89+.19*chop;
    float force=(.45+.62*wind+.38*gust)*(.38+.62*d);
    float2 v=float2(.0024*slope,.011*slope+.002*chop)*force;
    float2 first=uv+v, second=uv+float2(-v.x,v.y*1.75);
    float3 reflected=photo.sample(linearEdge,first).rgb;
    float3 hit=photo.sample(linearEdge,second).rgb;
    // Confine both reflection samples to the water polygon. Fade back to
    // the local colour across the inset shore instead of pulling in land.
    if(measured) {
        float3 local=photo.sample(linearEdge,uv).rgb;
        reflected=mix(local,reflected,smoothstep(.08,.98,shore.sample(linearEdge,first).r));
        hit=mix(local,hit,smoothstep(.08,.98,shore.sample(linearEdge,second).r));
    }
    reflected=mix(reflected,hit,.26);
    float glint=smoothstep(.56,1.12,slope+.15*chop);
    float3 lamp=night ? float3(1.,.59,.22):float3(.85,.93,1.);
    float light=.10+max(hit.r,reflected.r);
    if(bay && night)light+=.60*exp(-pow(abs(uv.x-.655)*24.,2.));
    return reflected*(1.+.31*slope*force)+lamp*glint*light*force*.29;
}
float3 waterColour(texture2d<float> photo,float2 uv,float2 w,float phase,float wind,float seed,bool night,bool bay) {
    return waterColour(photo,uv,w,phase,wind,seed,night,bay,photo,false);
}

float spot(float2 p,float2 c,float2 span) {
    float2 r=(p-c)/span;
    return exp(-dot(r,r));
}
// Preserve the photographed tower lighting and its existing red beacons.
float3 gateBeacons(float2 p,float phase,bool dark) {
    if(!dark || p.x<.60) return float3(0.);
    float beacon=pow(max(0.,cos(phase*tau*34.)),5.);
    return float3(1.,.095,.038)*beacon*(spot(p,float2(.742,.067),float2(.006,.013))+
                                       spot(p,float2(.777,.067),float2(.006,.013)));
}
\(cityEffects)
// CITY_PASSES
float3 cameraDetail(texture2d<float> image,float2 pos,float3 center,float amount) {
    float2 texel=1./float2(image.get_width(),image.get_height());
    float2 dx=float2(texel.x,0.),dy=float2(0.,texel.y);
    float3 a=image.sample(linearEdge,pos+dx).rgb,b=image.sample(linearEdge,pos-dx).rgb;
    float3 c=image.sample(linearEdge,pos+dy).rgb,d=image.sample(linearEdge,pos-dy).rgb;
    float3 high=max(max(a,b),max(c,d)),low=min(min(a,b),min(c,d));
    float diff=dot(center-.25*(a+b+c+d),float3(.2126,.7152,.0722));
    float gain=amount*smoothstep(.002,.014,abs(diff))*(1.-smoothstep(.12,.34,abs(diff)));
    return clamp(center+gain*clamp(diff,-.058,.058),min(low,center),max(high,center));
}

float2 clockPanelInset(constant Params &p,float2 px) {
    float2 panel=p.tile.xy/p.screen.zw;
    float2 pos=p.screen.xy*panel+px;
    return min(pos,panel-pos);
}
float clockPanelRim(float2 inset) {
    return 24.-length(max(24.-inset,float2(0.)));
}

fragment float4 weather(Vertex in [[stage_in]],constant Params &p [[buffer(0)]],
                        texture2d<float> photo [[texture(0)]],texture2d<float> sky [[texture(1)]],
                        texture2d<float> mask [[texture(2)]],texture2d<float> caption [[texture(3)]],
                        texture2d<float> shore [[texture(4)]],texture2d<float> fleet [[texture(5)]]) {
    if(any(in.uv<0.) || any(in.uv>1.))discard_fragment();
    bool camera=p.cinema.x>.5;
    float2 uv=(camera && p.city.x==3.) ? manhattanRay(in.st,p):in.st;
    // A little virtual sky above the exceptionally high bridge tip. Never
    // repeat the pylon into this area when the camera changes direction.
    if(uv.y<0.)uv=float2(uv.x+(abs(uv.x-.623)<.018 ? .036:0.),-uv.y);

    // The static underlay owns the soft margin, including camera cards.
    // A clamp-to-edge sample here would smear the first shoreline column.
    if(p.crop.x+in.uv.x*p.crop.z<0. || (!camera && any(uv>1.)))discard_fragment();
    float extension=1.;
    if(camera && p.city.x==4. && uv.x<.156) {
        extension=smoothstep(-.025,.156,uv.x);
        if(uv.x<0.)uv.x=0.;
    }
    float2 px=in.uv*p.tile.xy;
    float corner=p.tile.z;
    float2 edge=max(float2(0),abs(px-.5*p.tile.xy)-.5*p.tile.xy+corner);
    float cover=(camera ? 1.:mask.sample(linearEdge,in.uv).r)*p.clock.w;
    if(length(edge)>corner || cover<.001)discard_fragment();
    int id=int(p.city.x);
    bool night=p.city.y==2.,dark=night || p.city.y==1.;
    float phase=p.clock.x/120.,seed=p.clock.y,wind=p.clock.z;
    float3 original=photo.sample(linearEdge,uv).rgb;
    float3 raw=original;
    if(camera) {
        float density=p.tile.x*p.cinema.y/(p.crop.z*float(photo.get_width()));
        float amount=(id==4 ? .53:.32)*smoothstep(.67,1.25,density);
        if(amount>.01)raw=cameraDetail(photo,uv,raw,amount);
    }
    float3 rgb=raw;
    float alpha=0.;
    // The illumination texture stores only the top 64% of a plate. A sky
    // extending lower than that (Paris sunrise, for example) must never
    // clamp its last valid sky texel into the city/foreground.
    // A zero wind-axis flag preserves photographed directional light
    // (such as the Eiffel Tower searchlight) instead of cloning its beam.
    float4 here=sky.sample(linearEdge,float2(uv.x,uv.y/.64));
    here.a*=(1.-smoothstep(.55,.64,uv.y))*step(.001,abs(p.breeze.x));
    float2 w=(uv-p.water.xy)/max(p.water.zw-p.water.xy,float2(.001));
    bool measured=id==0 && p.city.z==1.;
    if(here.a>.002) {
        float dist=length((uv-p.sun.xy)*float2(2.65,1.));
        here.a*=smoothstep(.035,.27,dist)*(1.-p.sun.z*.7);
        if(id==3)here.a*=1.-smoothstep(p.city.y==1. ? .35:.39,.43,uv.y);
        float3 moved=id==2 ? szCloud(photo,sky,uv,here,p,phase,wind,night):cloudLayer(photo,sky,uv,here,phase,wind,seed,night,p.breeze);
        // Move the photo itself. Keep camera sharpening on fixed silhouettes.
        rgb=moved+(raw-original)*(1.-smoothstep(.0,.12,here.a));
        alpha=1.;
    } else if((id==0 || id>7 || p.city.w>.5) && all(w>0.) && all(w<1.)) {
        alpha=soft(w.x,0.,1.,.047)*soft(w.y,0.,1.,.09);
        if(id==1)alpha*=1.-smoothstep(.586,.635,uv.x)*smoothstep(.70,.79,uv.y);
        if(measured)alpha*=shore.sample(linearEdge,uv).r;
        if(alpha>.001)rgb=waterColour(photo,uv,w,phase,wind*p.breeze.w,seed,night,id==1,shore,measured);
    }
    float3 base=mix(raw,rgb,alpha);
    rgb=base;
    if(id==0 || id>7) {
        if(!measured)rgb=cityScene(uv,base,raw,photo,p,phase,wind,night,dark);
    } else if(p.event[1].x>0. || p.city.w>.5) {
        // SEVEN_BEGIN
        switch(id) {
        case 1: rgb=pacificScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        case 2:
            rgb=shenzhenScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);
            break;
        case 3: rgb=newyorkScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        case 4: rgb=brazilScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        case 5: rgb=sydneyScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        case 6: rgb=londonScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        case 7: rgb=aucklandScene(uv,base,raw,photo,sky,fleet,p,phase,wind,night,dark);break;
        }
        // SEVEN_END
    }
    alpha=1.;
    if(id==1) {
        rgb=pacificTraffic(rgb,uv,p,phase);
        float3 light=gateBeacons(uv,phase,dark);
        if(any(light>.001)) {
            rgb=rgb*(1.-.72*saturate(light.r-light.g))+light;
        }
    }
    float wetSky=saturate(max(max(p.wx.x*1.22-.18,p.wx.y),max(p.sz.x*2.4,p.wx.z*2.)));
    bool weatherOn=any(p.wx>0.) || p.sz.x>0. || p.sz.y>0. || p.sz.w>0.;
    if(weatherOn) {
        rgb=wxLight(uv,rgb,p,night,dark,here.a);
        switch(id) {
        case 2: rgb=shenzhenWeather(uv,rgb,photo,p,night,dark);break;
        case 1: rgb=pacificWeather(uv,rgb,photo,p,night,dark);break;
        case 3: rgb=newyorkWeather(uv,rgb,photo,p,night,dark);break;
        case 4: rgb=brazilWeather(uv,rgb,photo,p,night,dark);break;
        case 5: rgb=sydneyWeather(uv,rgb,photo,p,night,dark);break;
        case 7: rgb=aucklandWeather(uv,rgb,photo,p,night,dark);break;
        }
    }
    if(camera) {
        if(id==4) {
            if(extension<1.) {
                float3 fog=photo.sample(linearEdge,float2(.109,.205)).rgb;
                rgb=mix(fog*(.99-.65*smoothstep(.0,.90,uv.y)),rgb,extension);
            }
        }
        if(weatherOn)rgb=wxParticles(in.uv,rgb,p,night,dark);
        float4 fixedLayer=caption.sample(captionPixel,in.uv);
        return float4(saturate(rgb)*(1.-fixedLayer.a)+fixedLayer.rgb,1.)*cover;
    }
    // Paint directly over the native static hands. A residual calculated
    // against the original photograph would produce a second pair of hands.
    if(id==6 && abs(uv.x-.8644)<.010 && abs(uv.y-.338)<.026) {
        float2 face=float2(night ? 1770.5:1770.,night ? 258.5:p.city.y==1. ? 259.5:p.city.y==3. ? 260.:261.);
        float radius=length(uv*float2(2048.,768.)-face);
        float ink=(1.-smoothstep(15.3,17.3,radius))*cover;
        return float4(saturate(rgb),1.)*ink;
    }
    // Match the panel's stationary scrim and leave type, controls and the
    // original twilight light intact. Coordinates are top down in the shader.
    float fade=1.;
    if(p.tile.w==1.) {
        float stop=min(.49,128./p.tile.x);
        fade=mix(.14,1.,smoothstep(stop*.55,min(1.,stop+.24),in.uv.x));
    } else if(p.tile.w==2.) {
        fade=smoothstep(24.,68.,p.tile.y-px.y);
    } else if(p.tile.w==3.) {
        fade=smoothstep(.20,.68,in.uv.x);
    } else if(p.tile.w==4.) {
        fade=soft(in.uv.y,0.,1.,.4);
    }
    if(weatherOn)rgb=wxParticles(in.uv,rgb,p,night,dark);
    if(wetSky>0. && p.tile.w==1.) {
        float open=smoothstep(50.,117.,min(px.y,p.tile.y-px.y));
        float room=smoothstep(147.,220.,p.tile.y)*open;
        fade=mix(fade,1.,room*wetSky);
        float2 inset=clockPanelInset(p,px);
        float rim=clockPanelRim(inset);
        if(all(inset<24.)) fade*=smoothstep(.0,1.,rim);
    }
    if(p.crop.x<-.0001) {
        float width=min(.19,max(18.*p.crop.z/p.tile.x,-.78*p.crop.x));
        fade*=smoothstep(0.,width,uv.x);
    }
    if(p.sun.w>.5 && p.tile.w!=0.) fade*=fade;
    alpha*=cover*fade*(1.-.35*p.sun.z);
    // Encode only the change in radiance. A zero delta has zero alpha,
    // so stationary gradients and details cannot acquire a rectangular edge.
    float3 delta=saturate(rgb)-raw;
    bool skyOnly=here.a>.002 && all(saturate(rgb)==saturate(base));
    if(skyOnly && p.tile.w!=0.) {
        float shoulder=1.-fade;
        // The panorama card itself is square. Respect the outer AppKit
        // window's rounded clip even when rendering directly to a bitmap.
        if(p.tile.w==1.) {
            float2 inset=clockPanelInset(p,px);
            float rim=clockPanelRim(inset);
            alpha*=smoothstep(1.5,3.,rim);
            float reach=min(p.tile.x*.94,149.+clamp(.36*p.tile.x,95.,172.));
            shoulder=(night ? .61:.79)*(1.-smoothstep(.26,1.,px.x/reach));
            if(p.tile.y>=148. && p.sun.w<.5)
                shoulder*=mix(.105,1.,1.-smoothstep(48.,134.,min(px.y,p.tile.y-px.y)));
        }
        // Tiny changes to saturated channels must not punch bright pinholes
        // in the caption scrim. Bound opacity by the actual colour change.
        float peak=max(abs(delta.r),max(abs(delta.g),abs(delta.b)));
        if(peak<.003)return float4(0.);
        float3 ink=night ? float3(.009,.026,.067):p.city.y==1. ? float3(.141,.082,.127):
                   p.city.y==3. ? float3(.102,.135,.208):float3(.021,.082,.156);
        raw=mix(raw,ink,shoulder);
        delta*=(1.-shoulder)*smoothstep(.003,.025,peak);
    }
    float floorValue=skyOnly ? .10:.015;
    float3 need=max(delta/max(1.-raw,floorValue),-delta/max(raw,floorValue));
    float opacity=clamp(max(need.r,max(need.g,need.b)),0.,1.);
    // Occlude the solar/lunar artwork only where cloud thickens, using
    // the same exposure and protection mask as the rest of the weather.
    if(wetSky>0.) {
        float d=length((uv-p.sun.xy)*float2(2.75,1.));
        opacity=max(opacity,wetSky*(1.-smoothstep(.068,.285,d)));
    }
    return float4(clamp(raw*opacity+delta,0.,opacity)*alpha,alpha*opacity);
}
"""
#endif
