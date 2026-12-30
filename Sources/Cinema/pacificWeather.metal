// Golden Gate, original plate UV. Use the 3.6.4 shoreline even if the
// weather files precede the city passes in the assembled Metal source.
float pacificWater(float2 a);

// One impact per wetted cell. Stagger the lifetimes, vary the next impact
// while invisible and compress circles into ellipses towards the far bank.
float pacificImpact(float2 uv, float z, float t, float rain, float crosswind) {
    float2 grid=float2(uv.x*37.+2.*z,z*41.);
    float2 cell=floor(grid);
    float beat=t*144.+hash(cell);
    float age=fract(beat);
    float k=floor(beat);
    float seed=hash(cell+float2(7.,13.)*(k>=144. ? 0.:k));
    if(age>.90) return 0.;
    float active=smoothstep(seed-.07,seed+.07,.18+.89*rain);
    float2 local=fract(grid)-.5-.36*(float2(fract(seed*7.),fract(seed*19.))-.5);
    local.x-=age*.037*crosswind;
    float r=length(local);
    float rim=1.-smoothstep(.018,.105,abs(r-.035-.28*age));
    float drop=(1.-smoothstep(.01,.102,r))*(1.-smoothstep(.04,.21,age));
    return active*(rim+drop)*smoothstep(0.,.07,age)*(1.-smoothstep(.18,.9,age));
}

float3 pacificWeather(float2 uv, float3 rgb, texture2d<float> photo, constant Params &p, bool night, bool dark) {
    float x=uv.x,y=uv.y;
    if(x>=.734 || y<.295) return rgb;
    float rain=p.sz.x, snow=p.wx.z, gale=p.wx.w, crosswind=p.sz.z;
    float wind=max(gale,max(smoothstep(.22,.90,p.sz.w),smoothstep(.45,1.,abs(crosswind))));
    float mist=max(p.wx.y,max(.52*snow,.31*rain+.15*p.sz.y+.12*p.wx.x));
    float chop=max(wind,max(.47*rain,.32*p.sz.y));
    if(max(mist,chop)<=0.) return rgb;

    bool eco=p.city.w>.5;
    float t=fract(p.clock.x/120.);
    float dir=crosswind<0. ? -1.:1.;
    float breeze=smoothstep(.0,.26,abs(crosswind));
    // A low marine layer on the Marin ridge, then a faster tongue around
    // the distant tower foot. It falls away before the near tower legs.
    if(mist>0. && y<.665) {
        float bank=field(float2(10.*x-dir*6.*t,23.*y),6.);
        float strand=eco ? bank:field(float2(26.*x-dir*18.*t,44.*y+bank),18.);
        // At a reversal, fade the directional detail into a slow bank.
        if(breeze<1.) {
            float calm=field(float2(10.*x-2.*t,23.*y),2.);
            bank=mix(calm,bank,breeze);
            strand=mix(calm,strand,breeze);
        }
        float h=.457+.022*sin(16.*x)+.063*(bank-.5)+.021*(strand-.5);
        float high=1.-smoothstep(.008,.049+.05*mist,abs(y-h));
        float low=1.-smoothstep(.004,.035+.034*mist,abs(y-.541-.05*(strand-.5)));
        float depth=1.-smoothstep(.647,.734,x);
        float warm=smoothstep(.08,.38,rgb.r-rgb.b);
        float cover=(.45*high+.28*low)*(.47+.53*strand)*depth*(1.-.64*warm);
        float3 haze=night ? float3(.29,.335,.414):dark ? float3(.46,.48,.57):
                    p.city.y==3. ? float3(.865,.827,.78):float3(.816,.865,.90);
        rgb=mix(rgb,haze,cover*mist);
    }
    if(y<.53 || max(chop,snow)<=0.) return rgb;
    float wet=smoothstep(.001,.012,pacificWater(uv));
    if(wet<=0.) return rgb;

    // Add small wind-driven facets, never resample or displace the moving
    // sea, ships or the original foam. Keep the long shoreward swell.
    float depth=smoothstep(.565,.93,y);
    float z=log(1.+5.*(y-.53));
    float group=field(float2(dir*breeze*17.*x+5.*x+5.*z-42.*t,15.*z-3.*dir*breeze*x),42.);
    float ripple=field(float2((3.+15.*dir*breeze)*x+41.*z-151.*t+group,54.*x+8.*z),151.);
    float crest=smoothstep(.49,.91,ripple+.29*(group-.5));
    float stress=wet*(.31+.69*depth)*(.45+.55*group);
    float3 foam=night ? float3(.426,.51,.605):dark ? float3(.59,.63,.69):float3(.86,.91,.94);
    float white=chop*crest*(.16+.1*gale);
    // Extra spindrift on the exposed faces of the three surveyed reefs.
    if(wind>0. && x>.55 && x<.659 && y>.74 && y<.96) {
        float2 a=(uv-float2(.610,.807))*float2(2.33,1.);
        float2 b=(uv-float2(.639,.840))*float2(2.33,1.);
        float2 c=(uv-float2(.626,.899))*float2(2.33,1.);
        float edge=min(dot(a,a),min(dot(b,b),dot(c,c)));
        float spray=(1.-smoothstep(.0001,.0027,edge))*wind;
        white+=spray*(.17+.49*crest)*smoothstep(.19,.78,group);
    }
    if(!eco && rain>0. && y>.645)
        white+=.39*sqrt(rain)*smoothstep(.645,.84,y)*pacificImpact(uv,z,t,rain,crosswind);
    white+=.095*snow*(.34+.66*crest);
    // Let only actual amber bridge reflections catch extra glints. Use
    // the plate to reject a passing ship and preserve dark water between.
    if(dark && x>.53 && chop>0.) {
        float3 plate=photo.sample(linearEdge,uv).rgb;
        float glow=smoothstep(.53,.569,x)*smoothstep(.018,.23,min(plate.r-plate.b,rgb.r-rgb.b));
        rgb+=float3(1.,.62,.25)*glow*chop*wet*(.19*crest-.04*(1.-ripple));
        white*=1.-.66*glow;
    }
    rgb*=1.-stress*chop*.112*(1.-ripple);
    return saturate(mix(rgb,max(rgb,foam),stress*white));
}
