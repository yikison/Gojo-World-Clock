// Waterline, forward-facing bow and mast top of each material, in the original
// atlas. All six photographs were framed independently, not in equal cells.
constant float4 hullFrames[6]={
    float4(46,15,728,281),float4(780,90,1488,272),float4(186,299,582,704),
    float4(770,401,1513,636),float4(37,742,706,990),float4(775,708,1514,985)
};
constexpr sampler fleetSampler(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);

float4 hullMaterial(texture2d<float> fleet,float2 q,int rig,float lod) {
    float4 frame=hullFrames[rig];
    float2 size=frame.zw-frame.xy;
    float2 xy=frame.xy+float2(q.x+.5,1.+q.y*size.x/size.y)*size;
    if (any(xy<frame.xy) || any(xy>frame.zw)) return 0.;
    return fleet.sample(fleetSampler,xy/float2(1536.,1024.),level(lod));
}

float3 fleetPass(float3 rgb, texture2d<float> fleet, constant Params &p,
                 float2 uv,float2 keel,float2 tangent,float hullPt,int rig,
                 float life,float phase,float wind,float speed) {
    if (life<.001 || p.city.w>.5 || fleet.get_width()!=768 || hullPt<1.) return rgb;
    float2 meter=p.tile.xy/p.crop.zw;
    float2 q=(uv-keel)*meter/hullPt;
    q.x*=sign(tangent.x);
    bool sail=rig==2,freight=rig==3,fast=rig==4;
    float height=sail ? 1.13:.44;
    if(q.x>.67 || q.x< -3.5 || q.y< -height || q.y>.74) return rgb;
    float shaft=tau*(phase*(sail ? 27.:freight ? 15.:fast ? 48.:34.)+.17*rig);
    float sea=(.35+.65*wind)*(freight ? .42:fast ? 1.18:1.);
    float heave=(.014*sin(shaft)+.006*sin(tau*phase*17.+rig))*sea;
    float pitch=.030*sea*sin(shaft+1.64)+(fast ? .046:0.);
    float windLoad=sail ? (.075+.04*wind+.027*sin(phase*tau*9.+rig)):0.;
    // Recover the longitudinal coordinate on a gently yawed hull using the
    // course and water-plane foreshortening. The mast heels about the keel.
    float course=clamp(tangent.y*meter.y/max(.001,abs(tangent.x*meter.x)),-.29,.29);
    float yaw=atan(course*1.7);
    float2 model=float2(q.x/max(.82,cos(yaw)),q.y-heave+q.x*(pitch-.19*course));
    float flare=sail ? .035:freight ? .074:.125;
    model.x+=sin(yaw)*flare*(1.-saturate(4.*model.x*model.x));
    model.x+=windLoad*model.y;
    float lod=clamp(log2((hullFrames[rig].z-hullFrames[rig].x)*.46/(hullPt*p.cinema.y)),0.,3.7);
    float2 wave=float2(22.*uv.x+float(rig),q.y*9.-sin(shaft)*.23);
    float ripple=field(wave*float2(4.,2.)+float2(phase*96.,1.),32.)-.5;
    float salt=field(float2(15.*q.x+phase*48.,q.y*63.+sin(shaft)),24.);
    float wet=.009*sea*(ripple+sin(shaft+q.x*11.));
    float3 surface=rgb;
    bool night=p.city.y==2.,dusk=p.city.y==1.,dawn=p.city.y==3.;
    float3 sun=night ? float3(.36,.425,.54):dusk ? float3(.77,.54,.43):
               dawn ? float3(.95,.80,.70):float3(.965,.985,1.);
    float3 white=night ? float3(.35,.43,.54):dusk ? float3(.86,.72,.63):float3(.89,.95,.98);
    float wakeAxis=q.y-q.x*course;
    float trail=max(0.,-.24-q.x);
    if(q.x<.04 && abs(wakeAxis)<.69) {
        // Two divergent crests, a shear band, and a separately decaying wake.
        float depth=trail/(1.14+speed*1.44);
        float fade=soft(depth,0.,1.,.21);
        float arm=(.072+.028*sea)*trail+.039+.014*speed;
        float slope=abs(wakeAxis+.007*sin(trail*8.+shaft)+wet);
        float crest=gaussian((slope-arm+.024*ripple)/(.019+.017*depth));
        float secondary=gaussian((slope-arm*.66+.012*ripple)/.017);
        float turbulence=gaussian(slope/(.045+arm*.35));
        float froth=(crest*.69+secondary*.25+turbulence*.47)*(.29+salt*.71);
        float thrust=sail ? .37:freight ? .48:fast ? 1.18:.84;
        rgb=mix(rgb,white,saturate(froth*thrust*speed*fade*(1.-depth*.68)));
    }
    float contact=gaussian((q.y-.017-wet)/.052)*soft(q.x,-.61,.55,.16);
    rgb*=1.-contact*(night ? .32:.45);
    if(model.y>-.025 && abs(q.x)<.67) {
        float depth=max(0.,model.y+.008);
        float2 reflected=float2(model.x+ripple*(.13+.32*depth),-depth*1.64+.048*ripple);
        float4 hull=hullMaterial(fleet,reflected,rig,lod+.4);
        float3 reflection=hull.rgb*sun;
        float power=(.11+.37*salt)*exp(-7.*depth);
        rgb=rgb*(1.-hull.a*power)+reflection*power;
        if(night||dusk) {
            float shine=(.34+.66*salt)*exp(-depth*8.)*
                  (gaussian((q.x+.27+ripple*.13)/.064)+gaussian((q.x-.24+ripple*.13)/.077));
            rgb+=float3(.97,.56,.22)*shine*.36;
        }
    }
    // Premultiplied atlas texels prevent white borders around railings and sails.
    if(abs(model.x)<.53 && model.y<.035) {
        float4 mat=hullMaterial(fleet,model,rig,lod);
        float3 paint=mat.rgb*sun;
        float side=.87+.13*smoothstep(-.03,.42,model.x);
        paint*=side;
        if(sail)paint*=.96+.045*sin(18.*model.x+model.y*6.+sin(phase*tau*7.));
        float3 warm=float3(1.,.747,.364);
        if(night || dusk) {
            float a=soft(model.x,-.394,.334,.04);
            float band=rig==1 ? .097:rig==0 ? .144:rig==5 ? .113:rig==3 ? .208:.17;
            float row=gaussian((model.y+band)/.026);
            float lit=soft(fract((model.x+.46)*13.),.09,.86,.16);
            if(!sail && !fast)paint+=warm*(.34+.53*lit)*row*a*mat.a*(freight ? .27:.94);
            float2 lantern=sail ? float2(.02,-.99):float2(.363,-.118);
            paint+=float3(1.,.32,.095)*spot(model,lantern,float2(.027,.026))*.77;
        }
        float edge=1.-smoothstep(-.029,.019,model.y-wet);
        rgb=rgb*(1.-edge*mat.a)+paint*edge;
    }
    float bow=spot(q,float2(.385,-.002+wet),float2(.138,.023+.022*salt));
    float wash=spot(q,float2(-.408,.025+wet),float2(.171,.037));
    rgb=mix(rgb,white,saturate((bow*.72+wash*.52)*(.25+.75*salt)*speed));
    return mix(surface,rgb,saturate(life));
}
