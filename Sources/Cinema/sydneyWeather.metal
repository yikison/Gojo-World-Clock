// Sydney • Bennelong Point. The eight plates share this lens and waterline.
float sydneyShore(float x);
float2 sydneyTrack(float4 y, float u);

// Curved upper edges of the five groups of shells, in uncropped photo UV.
// The lower cut keeps the lit podium and the harbour windows intact.
float sydShell(float2 uv, float3 paint, bool dark) {
    float x=uv.x, y=uv.y, top, foot;
    if(x<.546 || x>.919) return 0.;
    if(x<.602) {
        top=.322+12.*(x-.559)*(x-.559);
        foot=.327+2.14*(x-.546);
    } else if(x<.645) {
        top=.262+26.*(x-.605)*(x-.605);
        foot=.480;
    } else if(x<.741) {
        float u=x-.645;
        top=.175+.53*u+18.*u*u;
        foot=.480+.047*smoothstep(.652,.714,x);
    } else if(x<.818) {
        top=.355+15.*(x-.792)*(x-.792);
        foot=.492+.031*smoothstep(.777,.804,x);
    } else {
        top=.442+.020*(1.-smoothstep(.0,.034,abs(x-.862)));
        foot=min(.535,min(.434+2.35*(x-.818),.440+4.1*(.919-x)));
    }
    float shell=smoothstep(top,top+.016,y)*(1.-smoothstep(foot-.020,foot,y));
    // Exclude blue sky, recesses, glass ribs and deep shade.
    return shell*smoothstep(-.09,.03,paint.r-paint.b)*
           smoothstep(dark ? .21:.39,dark ? .59:.84,paint.r);
}

// Follow the two existing keels. Keep the weather on the water behind the
// hulls, including across the 120 s join. The wake and mirror remain exposed.
float sydHull(float2 uv, constant Params &p, float phase, bool fast, bool night, bool dark) {
    bool dawn=p.city.y==3.;
    float start=fast ? (dark ? 51.:dawn ? 49.:41.):(night ? 85.:dark ? 86.:dawn ? 84.:88.);
    float span=fast ? (dark ? 24.:dawn ? 25.:21.):(night ? 68.:dark ? 60.:dawn ? 62.:56.);
    float u=(fract(phase+(12.-start)/120.)*120.-12.)/span;
    float dx=uv.x-(fast ? 1.-u:u);
    if(abs(dx)>.14) return 0.;
    float4 path=fast ? float4(.859,.943,.811,.858):
                night ? float4(.758,.756,.812,.799):float4(.751,.749,.847,.824);
    float curve=sydneyTrack(path,u).x;
    float2 pt=p.tile.xy/p.crop.zw;
    // The viewport can clip a crossing but must not move its keel.
    float bottom=1.;
    float keel=curve;
    float width=(fast ? .56:1.)*min(.26*pt.y,.31*p.tile.y)*
                clamp(1.+2.12*(curve-(fast ? .872:.80)),.82,1.15);
    width=min(width,min(((keel-.635)*pt.y-1.)/.425,((bottom-keel)*pt.y-1.)/.25));
    if(width<(fast ? 10.:18.)) return 0.;
    float2 q=float2(dx,uv.y-keel)*pt/width;
    return (1.-smoothstep(.45,.60,abs(q.x)))*smoothstep(-.46,-.23,q.y)*
           (1.-smoothstep(-.026,.040,q.y));
}

// Project short-lived capillary rings onto the receding water. Randomize the
// next impact only after this one fades. Each cell completes whole cycles.
float sydDrops(float2 xy, float phase, float rain, float wind) {
    float2 grid=xy*float2(19.,9.4);
    float2 cell=floor(grid);
    float seed=hash(cell);
    float count=99.+floor(67.*seed);
    float clock=phase*count+hash(cell+17.);
    float age=fract(clock);
    float2 key=cell+float2(fmod(floor(clock),count),13.);
    float2 c=float2(hash(key),hash(key+37.));
    float2 d=fract(grid)-.5-(c-.5)*.32;
    d.x-=.026*wind*age;
    float r=length(d);
    float edge=r-(.024+.226*age);
    float rim=1.-smoothstep(.007,.060,abs(edge));
    float trough=1.-smoothstep(.006,.061,abs(edge+.061));
    float life=smoothstep(.0,.105,age)*(1.-smoothstep(.23,.98,age));
    float hits=smoothstep(.0,.22,.22+rain-hash(key+71.));
    return (rim-.70*trough)*life*hits*smoothstep(0.,.32,rain);
}

float3 sydneyWeather(float2 uv, float3 rgb, texture2d<float> photo, constant Params &p, bool night, bool dark) {
    float rain=p.sz.x, wind=p.sz.z, fog=p.wx.y, snow=p.wx.z;
    float gust=max(p.sz.w,p.wx.w);
    float cloud=max(p.wx.x,max(rain,max(snow,p.sz.y)));
    float rough=saturate(.50*rain+.36*abs(wind)+.64*gust+.18*snow+.26*p.wx.w);
    if(max(max(cloud,fog),rough)<=0.) return rgb;
    float phase=fract(p.clock.x/120.);
    float margin=uv.y-sydneyShore(uv.x);
    if(margin<=0.) {
        if(uv.y<.17 || uv.y>.54 || uv.x<.546 || uv.x>.919 || cloud+snow+fog<=0.) return rgb;
        float shell=sydShell(uv,photo.sample(linearEdge,uv).rgb,dark);
        if(shell<=0.) return rgb;
        float shade=field(float2(uv.x*8.-phase*7.,uv.y*1.9+uv.x),7.);
        // Cloud shadow in daylight, soft bounce from the illuminated tiles at night.
        float3 diffuse=dark ? float3(1.,.80,.59):float3(.74,.83,.92);
        rgb*=1.-shell*cloud*(dark ? .038:.085+.115*shade);
        rgb+=shell*diffuse*((dark ? .045:.022)*cloud*shade+.043*fog);
        return mix(rgb,float3(.89,.92,.96),shell*snow*(dark ? .11:.29));
    }
    float wet=smoothstep(.006,.046,margin);
    float depth=saturate((uv.y-.585)/.415);
    float3 outRGB=rgb;
    if(rough>0.) {
        bool eco=p.city.w>.5;
        if(!eco && p.event[1].x>0.) {
            wet*=1.-sydHull(uv,p,phase,false,night,dark);
            if(!night) wet*=1.-sydHull(uv,p,phase,true,night,dark);
        }
        float z=log(1.+4.*depth);
        float chop=field(float2(uv.x*37.-phase*41.,z*15.+uv.x*3.),41.)-.5;
        // Opposing short crests ride over the longer primary swell. Signed
        // crosswind tilts the fronts without changing the loop frequency.
        float a=9.6*z+.42*chop+wind*uv.x*6.4;
        float wave=sin(tau*(a+phase*133.));
        if(!eco) wave=.72*wave+.28*sin(tau*(14.*z-4.2*wind*uv.x+.31*chop+phase*173.));
        float gain=rough*(.46+.54*depth);
        float3 glint=night ? float3(.32,.39,.52):dark ? float3(.70,.68,.70):float3(.80,.91,.98);
        // Modulate the already moving reflection. Do not resample the still plate.
        float facet=gain*wave*(.84+.65*chop);
        outRGB+=facet*(.225*rgb+.057*glint);
        float crest=smoothstep(.42,.94,facet)*(.09*gust+.14*p.wx.w);
        outRGB=mix(outRGB,glint,crest);
        if(rain>0.) {
            float drop=sydDrops(float2(uv.x,z),phase,rain,wind);
            // Limit the dark rim by local radiance in the unlit harbour.
            float3 bounce=glint*(drop<0. ? min(1.,rgb.g*4.):1.);
            outRGB+=drop*(.59+.41*depth)*(.17*bounce+.08*rgb);
        }
    }
    float haze=fog*(1.-smoothstep(.0,.26,margin));
    float3 air=night ? float3(.20,.24,.32):dark ? float3(.47,.42,.44):float3(.69,.77,.83);
    outRGB=mix(outRGB,air,.29*haze+.044*cloud);
    return saturate(mix(rgb,outRGB,wet));
}
