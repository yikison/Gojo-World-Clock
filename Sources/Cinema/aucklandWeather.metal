// Waitematā Harbour. Relight the existing composite in place: never resample
// the plate across a mast, a wake or the narrow reflection of a lit window.
float3 aucklandWeather(float2 uv, float3 rgb, texture2d<float> photo,
                       constant Params &p, bool night, bool dark) {
    float rain=p.sz.x, cloud=p.wx.x, fog=p.wx.y, snow=p.wx.z;
    float wind=p.sz.z, cyclone=p.wx.w;
    float gust=max(p.sz.w,cyclone);
    float squall=max(max(rain,.65*p.sz.y),max(snow,cyclone));
    float veil=max(fog,.64*squall+.18*cloud);
    float chop=max(max(gust,.72*abs(wind)),.66*squall);
    if(max(veil,chop)<=0.) return rgb;

    // Undo the sunrise texture trim, as in aucklandScene.
    bool morning=p.city.y==3.;
    float2 a=morning ? uv*.904+float2(.096,.048):uv;
    float x=a.x, y=a.y;
    float t=fract(p.clock.x/120.);
    float travel=wind<0. ? -t:t;
    float drift=smoothstep(.0,.24,abs(wind));
    float lum=dot(rgb,float3(.24,.64,.12));

    // The banks sit higher over the city than over Rangitoto. Keep the
    // antenna, observation deck, lit shaft and foreground wharf in front.
    if(y<.66) {
        if(y<=.20 || veil<=0.) return rgb;
        float city=smoothstep(.32,.69,x);
        float bank=field(float2(8.*x-8.*travel,10.*y+3.),8.);
        if(drift<1.) bank=mix(field(float2(8.*x-4.*t,10.*y+3.),4.),bank,drift);
        float center=.602-.155*city+.075*(bank-.5);
        float height=(y-center)/(.078+.071*city+.028*fog);
        float layer=exp(-height*height)*smoothstep(.20,.34,y)
                    *(1.-smoothstep(.58,.653,y));
        float tower=1.-smoothstep(.012,.028,abs(x-.784));
        layer*=1.-tower*(1.-smoothstep(.48,.535,y));
        float lights=dark ? smoothstep(.18,.57,lum):smoothstep(.65,.95,lum);
        float3 air=night ? float3(.195,.25,.34):dark ? float3(.41,.43,.51):
                   morning ? float3(.68,.66,.65):float3(.66,.73,.79);
        float density=veil*layer*(.43-.22*city)*(.61+.78*bank);
        return mix(rgb,air,density*(1.-.91*lights));
    }

    // Leave both sailing tracks clear, including the night ferry. Break up
    // reflected light only below the near keel. The dawn sun path stays gold.
    float nearWater=smoothstep(.804,.847,y-.049*x);
    if(nearWater<=0.) return rgb;
    float gap=1.-.32*fog-.22*cloud;
    float3 result=rgb*(1.-nearWater*(.063*cloud+.11*fog));
    if(chop<=0.) return result;
    float reach=y-.049*x;
    float facet=field(float2(47.*x-94.*travel,121.*reach+4.*x),47.);
    // A head-on gust has no signed crosswind. Let ripples approach
    // shore instead of freezing, and blend smoothly through wind reversal.
    if(drift<1.) facet=mix(field(float2(121.*reach-66.*t,47.*x),66.),facet,drift);
    float crest=smoothstep(.54,.93,facet);
    float trough=smoothstep(.48,.88,1.-facet);
    float light=smoothstep(.035,.62,lum);
    float strength=nearWater*chop*gap;
    result+=strength*rgb*((.17+.22*light)*crest-.23*trough);
    // Wind tears the tops off small waves. Only a verified warning adds
    // cyclone spray. In darkness the foam borrows the local light.
    float froth=smoothstep(.68,.99,facet)*(.075*gust+.092*cyclone);
    result+=nearWater*froth*(1.-rgb)*(dark ? .15+.85*light:.78);

    // Sparse, foreshortened impact rings. Each cell has a different
    // centre, lifetime and start phase; fade to zero before recycling.
    if(rain>0. && p.city.w<=.5) {
        float2 grid=float2(29.*x+3.*reach,24.*reach);
        float2 cell=floor(grid);
        float seed=hash(cell);
        float age=fract(t*(132.+floor(seed*60.))+hash(cell+17.));
        float2 d=fract(grid)-.5-.24*(float2(seed,hash(cell+5.))-.5);
        d.x-=.055*age*wind;
        float radius=length(d);
        float rim=1.-smoothstep(.021,.088,abs(radius-.31*age));
        float body=1.-smoothstep(.0,.20,radius);
        float pulse=smoothstep(0.,.18,age)*(1.-smoothstep(.28,1.,age));
        float impact=nearWater*rain*pulse*(1.-.55*gust);
        result+=impact*(.16*rim*(1.-rgb)*(dark ? .18+.82*light:1.)-.15*body*rgb);
    }
    return saturate(result);
}
