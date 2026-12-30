#if !BASIC
// CityScore is a compact list of photo-space paths and regions. All clocks
// use the same continuous 120s phase. Local events can be silent for long
// stretches; different speeds, tides and wakes keep harbours distinct.
let cityEffects = """
float gaussian(float x) { return exp(-x*x); }
float lineDist(float2 v,float2 a,float2 b) {
    float2 e=b-a;
    return length(v-a-e*saturate(dot(v-a,e)/max(dot(e,e),1.e-7)));
}
float coastNoise(float2 v) {
    return .54*field(v,128.)+.30*field(v*2.3,128.)+.16*field(v*5.4,128.);
}
float3 vessel(float2 pos,float size,float visibility,int type,float phase,int city,bool night,float3 rgb) {
    // x points to the bow, y down from the waterline. Roll, passage and
    // displacement of the bow wave share the vessel's local coordinates.
    float2 p=pos/size;
    if(p.x < -3.8 || p.x>.65 || p.y< -1.4 || p.y>.81)return rgb;
    float swell=tau*(phase*37.+.07*city);
    p.y+=.022*sin(swell)+.028*p.x*cos(swell);
    p.y+=.042*p.x*p.x+.014*p.x;
    float hull=soft(p.x,-.49,.51,.043)*soft(p.y,-.096,.048,.032);
    hull*=1.-smoothstep(.425,.52,p.x+.65*p.y);
    float trail=saturate((-p.x-.26)/3.3);
    float k=coastNoise(p*float2(15.,47.)+float2(1.4*sin(swell),cos(swell)));
    float track=abs(p.y-.022-.018*sin(swell+4.*p.x))-.37*trail;
    float wake=gaussian((track+.07*(k-.5))/(.026+.054*trail));
    wake*=soft(p.x,-3.6,-.25,.42)*(.37+.63*k);
    float3 paint=float3(.083,.133,.177);
    float3 cabin=float3(.94,.95,.91);
    float facing=smoothstep(.16,.38,p.x);
    float shade=.76+.21*facing+.045*sin(p.x*43.);
    cabin*=shade; paint*=.78+.35*facing;
    float3 surface=rgb;
    float structure=0.,windows=0.;
    if(type==4) {
        float mast=p.x+.056+.13*p.y+.041*sin(phase*tau*8.)*p.y;
        float sail=soft(p.y,-1.07,-.136,.062)*soft(mast,-.47,.39,.038);
        float head=1.-smoothstep(.0,.048,abs(mast)-(.42+.41*p.y));
        float cloth=sail*head*(1.-soft(mast,-.035,.009,.016));
        cabin*=.89+.11*sin(mast*13.+phase*tau*3.);
        structure=cloth;
        wake*=.38;
    } else {
        float lower=soft(p.x,-.425,.365,.035)*soft(p.y,-.226,-.072,.028);
        float upper=soft(p.x,-.253,.264,.042)*soft(p.y,-.327,-.212,.028);
        float rail=soft(p.x,-.46,.4,.02)*soft(p.y,-.095,-.046,.014);
        upper*=1.-smoothstep(.15,.27,p.x-.4*(p.y+.22));
        float stack=soft(p.x,-.156,-.094,.014)*soft(p.y,-.427,-.30,.019);
        structure=max(max(lower,upper),max(rail,stack));
        cabin*=1.-.45*stack;
        cabin+=.21*soft(p.y,-.239,-.19,.015);
        windows=soft(p.y,-.19,-.11,.021)*soft(p.x,-.39,.32,.04)*soft(fract((p.x+.46)*9.),.08,.94,.14);
        windows+=soft(p.y,-.312,-.246,.02)*soft(p.x,.078,.24,.02);
    }
    float reflection=soft(p.y,.03,.49,.104)*soft(p.x+.10*(k-.5),-.5,.48,.08);
    rgb=mix(rgb,night ? cabin:paint,.27*reflection*k);
    rgb+=wake*(night ? .14:.37);
    rgb=mix(rgb,paint*(night ? .38:1.),hull);
    float3 glass=night ? float3(1.,.81,.49):float3(.11,.21,.24);
    rgb=mix(rgb,mix(cabin*(night ? .45:1.),glass,windows),structure);
    if(night)rgb+=float3(1.,.36,.14)*spot(p,float2(.39,-.125),float2(.07,.07));
    float froth=spot(p,float2(.422,.013),float2(.098,.064))*k;
    rgb+=froth*(night ? .24:.67);
    rgb=mix(rgb,surface,.15+.28*smoothstep(-.11,.02,p.y));
    return mix(surface,rgb,visibility);
}
float3 cityScene(float2 uv,float3 rgb,float3 raw,texture2d<float> photo,constant Params &p,
                 float phase,float wind,bool night,bool dark) {
    float ratio=float(photo.get_width())/float(photo.get_height());
    int city=int(p.city.x);
    for(int i=0;i<12;i+=2) {
        float4 box=p.event[i],style=p.event[i+1];
        int kind=int(style.x);
        if(kind==0)break;
        float gain=style.y,clock=phase*style.z+style.w;
        float f=fract(clock),t=clock*tau;
        float2 span=box.zw-box.xy;
        float3 warm=float3(1.,.69,.35);
        if(kind<=5) {
            bool ship=kind==3 || kind==4;
            bool birds=kind==5;
            float duty=ship ? (kind==4 ? .80:.64):birds ? .29:1.;
            if(f>=duty)continue;
            float u=f/duty,vis=soft(u,0.,1.,ship ? .095:.105);
            float2 center=mix(box.xy,box.zw,u);
            float2 v=(uv-center)*float2(ratio,1.);
            if(ship) {
                float scale=.071*gain;
                rgb=vessel(float2(v.x*sign(span.x),v.y),scale,vis,kind,phase,city,night,rgb);
            } else if(birds && length(v)<.17) {
                for(int j=0;j<3;j++) {
                    float2 d=v+float2(.042*j*sign(span.x),.013*j+.013*sin(t*3.+j));
                    d.y+=.024*sin(u*3.14159)+.012*sin(t*4.+j);
                    float reach=.012*gain*(1.-.10*j);
                    float beat=.45+.5*cos(tau*phase*(231.+j*7.)+j);
                    float wing=abs(d.y+abs(d.x)*beat);
                    float shape=(1.-smoothstep(.0016,.0047,wing))*(1.-smoothstep(reach*.69,reach*1.17,abs(d.x)));
                    rgb=mix(rgb,float3(.092,.116,.158),shape*vis*.85);
                }
            } else if(kind<=2 && length(v)<.043) {
                float sz=gain;
                float glare=spot(v,float2(0),float2(.018,.007)*sz);
                float car=spot(v,float2(0),float2(.01,.0047)*sz);
                float3 color=kind==2 ? float3(1.,.057,.012):float3(1.,.95,.81);
                if(dark)rgb=rgb*(1.-car*vis*.58)+color*(glare*.39+car)*vis;
                else rgb=mix(rgb,kind==2 ? float3(.115,.131,.155):float3(.93,.94,.91),vis*car);
            }
            continue;
        }
        float2 local=(uv-box.xy)/span;
        if(any(local<0.) || any(local>1.))continue;
        float region=soft(local.x,0.,1.,.16)*soft(local.y,0.,1.,.16);
        float2 q=local-.5;
        float lum=dot(raw,float3(.24,.64,.12));
        if(kind==6) {
            float pulse=pow(max(0.,cos(t)),4.);
            rgb+=float3(1.,.064,.019)*pulse*gain*exp(-dot(q,q)*22.);
        } else if(kind==7) {
            float h=hash(floor(uv*float2(232.,78.)));
            float active=soft(fract(phase*(style.z+floor(h*4.))+h*51.),0.,.51,.09);
            // Change only small existing light sources, never the sky
            // visible through gaps in the buildings at twilight.
            float2 stepUV=1.8/float2(photo.get_width(),photo.get_height());
            float3 x=photo.sample(linearEdge,uv+float2(stepUV.x,0.)).rgb+photo.sample(linearEdge,uv-float2(stepUV.x,0.)).rgb;
            float3 y=photo.sample(linearEdge,uv+float2(0.,stepUV.y)).rgb+photo.sample(linearEdge,uv-float2(0.,stepUV.y)).rgb;
            float peak=lum-dot((x+y)*.25,float3(.24,.64,.12));
            float windows=smoothstep(.25,.62,lum)*smoothstep(.40,.72,h)*smoothstep(.065,.29,peak);
            rgb*=1.+region*windows*(active-.68)*gain*.84;
        } else if(kind==8 || kind==13) {
            float x=mix(-.46,1.48,f);
            float lobe=gaussian((local.x-x+q.y*.37)/(kind==8 ? .115:.38));
            if(kind==8)rgb+=region*lobe*gain*float3(.24,.224,.180)*(.37+lum);
            else rgb*=1.-region*lobe*gain*.27;
        } else if(kind==9) {
            // Wind travels through neighbouring crowns. Branch bases stay fixed.
            float3 color=raw;
            float leaf=smoothstep(.004,.05,color.g-color.b)*smoothstep(-.021,.041,color.g-color.r);
            float gust=field(float2((uv.x-p.breeze.x*phase*4.)*6.,uv.y*12.),6.);
            float b=t-uv.x*24.*p.breeze.x+uv.y*6.+gust*2.;
            float motion=.62*sin(b)+.28*sin(2.*b+uv.y*41.)+.10*sin(4.*b+uv.x*163.);
            float2 shift=float2(.0066*motion,.0033*cos(b*2.))*(.35+wind)*(.35+gust)*gain;
            float3 swaying=photo.sample(linearEdge,uv+shift).rgb;
            swaying*=1.+.107*gust*cos(b*1.3-.3*t);
            rgb=mix(rgb,swaying,leaf*region);
        } else if(kind==10) {
            float v=field(float2((local.x-f*p.breeze.x)*4.,q.y*2.+style.w),4.);
            rgb=mix(rgb,float3(.79,.84,.88),v*gain*region*(dark ? .09:.17));
        } else if(kind==11) {
            float3 moving=waterColour(photo,uv,local,phase,wind*gain,style.w*41.,night,false);
            rgb=mix(rgb,moving,region*.78);
        } else if(kind==12) {
            float n=coastNoise(float2(local.x*23.,local.y*11.+.5*sin(t)));
            float z=gaussian(6.*(local.y-f+.15*(n-.5)));
            rgb=mix(rgb,float3(.92,.965,1.),region*n*z*gain*(dark ? .28:.7));
        } else if(kind==14) {
            float lit=smoothstep(.19,.78,lum);
            rgb+=warm*gain*region*lit*(.122*sin(t)+.077*sin(t*2.+local.x*4.));

        }
    }
    return rgb;
}
"""
#endif
