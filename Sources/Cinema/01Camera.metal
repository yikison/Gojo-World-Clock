// Local coordinates on the original X bridge, not geographic measurements.
// Unproject a continuous surface through the deck, ramp and riverbank. The
// pylon and cables sit on one plane, so both stay straight. Keeping the bend
// joined to the banks avoids the seam from a second independently drawn strip.
float2 bridgeProject(float2 st,constant Params &p,thread float &z) {
    bool night=p.city.y==2.;
    float2 center=night ? float2(.608,.341):float2(.607,.318);
    float2 lens=float2(.8055,.8055*p.cinema.w);
    float orbit=sin(tau*p.clock.x/120.);
    float rad=(tau*8./360.)*orbit;
    float sn=sin(rad),cs=cos(rad), travel=orbit*orbit;
    float lateral=abs(st.x-center.x);
    float d=1.+.085*smoothstep(.131,.277,lateral)+.046*smoothstep(.29,.414,lateral);
    float top=night ? .829:.776;
    float bend=smoothstep(top,1.045,st.y);
    float ramp=smoothstep(.387,.506,st.x)*(1.-smoothstep(.571,.624,st.x));
    d-=.091*bend*ramp;
    float rise=(night ? .764:.710)+.126*saturate((st.x-.814)*5.4);
    d-=.113*smoothstep(.804,1.,st.x)*smoothstep(rise-.069,rise+.046,st.y);
    float3 obj=float3((st-center)/lens,1.)*d;
    float3 forward=float3(-sn,0.,cs),right=float3(cs,0.,sn);
    // Approach along the tangent, always looking through the pylon. The
    // original crop, without synthetic sky or added zoom, is frame zero.
    float3 eye=float3(sn,0.,1.-cs)+forward*(.092*travel);
    float3 ray=obj-eye;
    z=dot(ray,forward);
    float2 film=center+lens*float2(dot(ray,right),ray.y)/z;
    film.y+=(night ? .035:.031)*travel;
    // Extend under the readout only when an extra-wide crop has no margin.
    float spare=max(0.,1.-p.crop.x-p.crop.z);
    float room=max(0.,-.047*orbit-.028*travel-spare);
    film.x+=room;
    if(st.x<-.06) {
        film.x=st.x-.23*smoothstep(.06,.25,-st.x);
        film.y=st.y;
        z=1.;
    }
    return (film-p.crop.xy)/p.crop.zw;
}

// The skyline is effectively at infinity. Resolve the much closer blocks
// separately in the fragment pass so the masonry never bends with a depth map.
constant float2 manhattanSize=float2(2048.,768.);

float manhattanTrim(constant Params &p) {
    return p.city.y==3. ? .020:0.;
}
float2 manhattanPlate(float2 uv, float trim) {
    return (uv*(1.-trim)+float2(trim,trim*.5))*manhattanSize;
}
float2 manhattanUV(float2 px, float trim) {
    return (px/manhattanSize-float2(trim,trim*.5))/(1.-trim);
}

float2 manhattanProject(float2 st,constant Params &p,thread float &z) {
    z=1.;
    return (st-p.crop.xy)/p.crop.zw;
}

float2 manhattanRay(float2 uv,constant Params &p) {
    return uv;
}

float2 manhattanFarRay(float2 hit,constant Params &p) {
    return hit;
}

// 112 x 48 strips. Vertex output includes an unprojected source coordinate
// and a linear screen coordinate so the clock cannot move with the camera.
vertex Vertex clockDiorama(uint id [[vertex_id]],uint row [[instance_id]],constant Params &p [[buffer(0)]]) {
    bool bridge=p.city.x==4.;
    float2 grid=float2(float(id/2)/112.,float((row)+(id&1))/48.);
    if(!bridge)grid=float2(float(id/2),float(id&1));
    float2 st=grid;
    if(bridge) {
        float extra=max(.23,p.crop.z-.76);
        st=grid*float2(1.+extra,1.13)-float2(extra,.09);
        // Beyond the left edge there is only the soft margin. Keep
        // those vertices out of the camera's near clipping plane.
    } else st.x=mix(min(0.,p.crop.x-.02),1.,st.x);
    float z=1.;
    float2 screenUV=bridge ? bridgeProject(st,p,z):manhattanProject(st,p,z);
    float2 xy=p.screen.xy+screenUV*p.screen.zw;
    float4 pos=float4((xy*float2(2.,-2.)-float2(1.,-1.))*z,.5*z,z);
    return {pos,screenUV,st};
}
