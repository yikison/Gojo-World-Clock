// Bennelong Point, fixed plate. UV is measured from the upper left before cropping.
float sydneyShore(float x) {
    return .589 + .033*smoothstep(.453,.464,x) + .009*smoothstep(.491,.559,x);
}

// Advect photographed reflections beneath two oblique trains of wind waves.
float3 sydneyWater(float2 uv, float3 raw, texture2d<float> photo, constant Params &p,
                   float phase, float wind, float margin, thread float2 &wave) {
    bool eco=p.city.w>.5, night=p.city.y==2., dusk=p.city.y==1.;
    float depth=saturate((uv.y-.585)/.415);
    float z=log(1.+4.*depth);
    float x=p.breeze.x*p.breeze.y<0. ? -uv.x:uv.x;
    float t=tau*phase;

    // Keep the slower harbor field as the input to hull contact and wakes.
    float flow=phase+.012*sin(3.*t+p.clock.y)+.003*wind*sin(6.*t+p.clock.y);
    float drift=field(float2(x*31.-23.*flow+z*.82,z*12.+p.clock.y),23.)-.5;
    float chop=0.;
    if(!eco)
        chop=field(float2(x*73.-47.*phase-1.7*z+drift,z*28.+1.8*drift+3.*x),47.)-.5;
    wave=float2(drift,chop);

    // The log depth crowds ripples toward the shore. Integer temporal
    // frequencies keep the 120-second wrap continuous at both frame rates.
    float swell=sin(tau*(5.8*z+1.65*x+.31*drift)-109.*t);
    float cross=eco ? 0.:sin(tau*(11.6*z-4.8*x+.34*drift+.16*chop)-151.*t);
    float wet=smoothstep(.009,.066,margin);
    float gust=(.70+.45*wind)*(.79+.21*clamp(p.breeze.w,.55,1.25));
    float depthGain=.53+.47*depth;
    float slope=.72*swell+.28*cross;
    float travel=gust*wet*depthGain;
    float2 shift=float2(.0038*swell-.0019*cross+.0034*drift,
                        mix(.0040,.0084,depth)*slope+.0038*drift);
    shift*=travel*smoothstep(0.,.014,1.-uv.y);
    float2 tap=uv+shift;
    tap.y=max(tap.y,sydneyShore(tap.x)+.003);
    float3 reflected=photo.sample(linearEdge,tap).rgb;

    // Facets turn away from or into the photographed light. The source
    // supplies the colour: dark water stays dark, and lamp columns stay put.
    float facets=(.74*swell+.26*cross)*(.67+.58*drift);
    float contrast=night ? .24:dusk ? .23:.175;
    reflected*=1.+contrast*travel*facets;
    return mix(raw,reflected,wet*.82);
}

// Cubic ordinate and derivative, with a tangent extension beyond the frame.
float2 sydneyTrack(float4 y, float u) {
    float s=saturate(u);
    float3 a=mix(y.xyz,y.yzw,s);
    float2 b=mix(a.xy,a.yz,s);
    float slope=3.*(b.y-b.x);
    return float2(mix(b.x,b.y,s)+(u-s)*slope,slope);
}

// Light the actual premultiplied atlas paint. Sample the very same windows
// below the wet edge, so there are no detached point lights on open water.
float4 sydneyPaint(texture2d<float> fleet, float2 model, int rig, float lod,
                   float part, float light) {
    float4 mat=hullMaterial(fleet,model,rig,lod);
    bool night=part==2., dusk=part==1., dawn=part==3.;
    float3 sun=night ? float3(.30,.365,.46):dusk ? float3(.72,.55,.46):
               dawn ? float3(.92,.79,.70):float3(.955,.985,1.);
    mat.rgb*=sun*(.91+.09*smoothstep(-.19,.39,model.x));
    if(night || dusk || dawn) {
        // Upper saloon glass and wheelhouse, in rig-local coordinates.
        float band=rig==0 ? soft(model.x,-.36,.31,.045)*gaussian((model.y+.143)/.021):
                            spot(model,float2(-.084,-.20),float2(.116,.035));
        float pane=soft(fract((model.x+.44)*13.),.06,.91,.15);
        float inside=band*(rig==0 ? .32+.55*pane:.47)*(night ? .72:dusk ? .72:.12);
        float3 amber=float3(1.,.72,.39);
        mat.rgb+=mat.a*amber*(inside+light*smoothstep(.036,.32,mat.r));
    }
    return mat;
}

float3 sydneyPass(float2 uv, float3 rgb, texture2d<float> fleet, constant Params &p,
                  float phase, float wind, float2 wave, bool fast,
                  float start, float duration, float4 path) {
    float u=(fract(phase+(12.-start)/120.)*120.-12.)/duration;
    if(u<=-.13 || u>=1.39) return rgb;
    float2 pt=p.tile.xy/p.crop.zw;
    float bottom=min(1.,p.crop.y+p.crop.w);
    float depth=saturate((bottom-.635)/.365);
    float2 curve=sydneyTrack(path,u);
    float dir=fast ? -1.:1.;
    float2 keel=float2(fast ? 1.-u:u,.635+depth*(curve.x-.635));
    // Keep size tied to the photographed headland, including portrait crops.
    // Clear the right-hand wharf with the mast even in short panoramic strips.
    float size=min(.26*pt.y,.31*p.tile.y);
    float hull=(fast ? .56:1.)*size*clamp(1.+2.12*(curve.x-(fast ? .872:.80)),.82,1.15);
    hull=min(hull,min(((keel.y-.635)*pt.y-1.)/.425,((bottom-keel.y)*pt.y-1.)/.25));
    if(hull<(fast ? 10.:18.)) return rgb;
    float dx=(uv.x-keel.x)*dir;
    float2 q=float2(dx,uv.y-keel.y)*pt/hull;
    if(q.x>.57 || q.x< -3.12 || q.y<-.44 || q.y>.59) return rgb;
    float life=soft(u,-.13,1.39,.055);
    float part=p.city.y;
    bool night=part==2., dusk=part==1., dawn=part==3.;
    float sea=.41+.58*wind;
    float shaft=tau*phase*(fast ? 41.:27.);
    float slope=curve.y*depth*pt.y/pt.x;
    float pitch=(fast ? .027:.0)+sea*.013*sin(shaft+.8);
    float heave=.008*sea*sin(shaft);
    float2 model=float2(q.x*(1.+slope*slope),q.y-heave+q.x*(pitch-.15*slope));
    float raster=hull*max(1.,p.cinema.y);
    float pixel=.65/raster;
    float wet=q.y-q.x*.15*slope+.018+(.021*wave.x+.013*wave.y)*sea;
    float3 surface=rgb;
    float3 foam=night ? float3(.20,.245,.30):dusk ? float3(.70,.62,.57):
                dawn ? float3(.94,.86,.77):float3(.92,.96,.99);
    // Follow the track left behind by the stern, not a rotating straight V.
    float tail=-q.x-.36;
    if(tail>0.) {
        float history=sydneyTrack(path,u+dx).x;
        float axis=q.y-(history-curve.x)*depth*pt.y/hull;
        float spread=.029+(fast ? .113:.077)*tail;
        float end=fast ? 2.72:1.94;
        if(tail<end && abs(axis)<spread+.15) {
            float brine=field(float2(tail*8.-phase*37.,axis*37.+3.*wave.x),37.);
            float side=abs(axis+.039*wave.y+.023*wave.x);
            float crest=gaussian((side-spread)/(.019+.016*tail+pixel));
            float wash=gaussian(side/(.037+.31*spread));
            float fade=smoothstep(0.,.15,tail)*(1.-smoothstep(.18,end,tail));
            float froth=(.69*crest+.66*wash)*fade*(.26+.73*brine);
            // A split crest remains visible against the sun path as a short trough.
            float trough=gaussian((side-spread-.031)/(.022+.013*tail+pixel));
            rgb*=1.-trough*fade*(.08+.16*brine);
            rgb=mix(rgb,foam,saturate(froth*(fast ? 1.06:night ? .59:.80)));
        }
    }
    if(abs(q.x)<.61 && q.y<.33) {
        int rig=fast ? 4:0;
        float lod=clamp(log2((hullFrames[rig].z-hullFrames[rig].x)*.46/raster),0.,3.7);
        float light=(dusk || night ? .105:dawn ? .058:0.)*
                    (gaussian((keel.x-.60)/.033)+gaussian((keel.x-.71)/.046)+.65*gaussian((keel.x-.92)/.024));
        float cut=smoothstep(-pixel,pixel,wet);
        float contact=gaussian((wet-.012)/(.029+pixel))*soft(q.x,-.54,.51,.094);
        rgb*=1.-contact*(night ? .40:.48);
        if(cut>0. && wet<.32) {
            float h=max(0.,wet);
            float2 mirror=float2(model.x+(.095+.55*h)*(wave.x+wave.y),
                                 -.024-h*(1.42+.65*wave.x)+.035*wave.y);
            float4 reflection=sydneyPaint(fleet,mirror,rig,lod+.55,part,light);
            float amount=cut*exp(-7.3*h)*(.47+.33*wave.y)*(1.-smoothstep(.21,.30,h));
            rgb+=(reflection.rgb-rgb*reflection.a)*amount;
        }
        if(cut<1. && abs(model.x)<=.5) {
            model.y=min(model.y,-.004);
            float4 paint=sydneyPaint(fleet,model,rig,lod,part,light);
            rgb+=(paint.rgb-rgb*paint.a)*(1.-cut);
        }
        float edge=gaussian((wet-.004)/(.013+pixel));
        float spray=.62*gaussian((q.x-.404)/.082)+.44*gaussian((q.x+.42)/.119);
        rgb=mix(rgb,foam,edge*spray*(.69+.52*wave.y)*(fast ? 1.:.88));
    }
    return mix(surface,rgb,life);
}

float3 sydneyScene(float2 uv, float3 rgb, float3 raw, texture2d<float> photo,
                   texture2d<float> sky, texture2d<float> fleet, constant Params &p,
                   float phase, float wind, bool night, bool dark) {
    float margin=uv.y-sydneyShore(uv.x);
    if(margin<=0.) return saturate(rgb);
    phase=fract(phase);
    float2 wave;
    rgb=sydneyWater(uv,raw,photo,p,phase,wind,margin,wave);
    if(p.city.w>.5 || fleet.get_width()!=768) return saturate(rgb);
    bool dawn=p.city.y==3.;
    // One continuous crossing through 120/0. Keep the harbour quiet after dark.
    float4 ferry=night ? float4(.758,.756,.812,.799):float4(.751,.749,.847,.824);
    rgb=sydneyPass(uv,rgb,fleet,p,phase,wind,wave,false,
                   night ? 85.:dark ? 86.:dawn ? 84.:88.,
                   night ? 68.:dark ? 60.:dawn ? 62.:56.,ferry);
    if(!night)
        rgb=sydneyPass(uv,rgb,fleet,p,phase,wind,wave,true,
                       dark ? 51.:dawn ? 49.:41.,dark ? 24.:dawn ? 25.:21.,
                       float4(.859,.943,.811,.858));
    return saturate(rgb);
}
