// After 01Camera.metal and newyork.metal. Track the visible roof in the
// existing 60 s pass, without displacing the plate or resampling the walls.
// x = foreground coverage, y = exposed snow/wet slab, z = windblown powder.
float3 nyWxRoof(float2 pt, constant Params &p, float wind, float snow) {
    if (pt.y < 414.) return 0.;
    if (pt.x>=758. && pt.x<847. && pt.y>=(pt.x<765. ? 745.:pt.x<789. ? 727.:pt.x<822. ? 702.:pt.x<840. ? 727.:758.))
        return float3(1.,0.,0.);
    float t = p.cinema.x>.5 ? fract(p.clock.x/60.) : 0.;
    float s = sin(tau*t);
    float2 drift = float2(14.,3.)*s*s;
    float aa = clamp(.55*2048.*p.crop.z/max(1.,p.tile.x*p.cinema.y),.55,3.);
    // Front to back: stop on a wall even if another snowy roof is behind it.
    for (int row=0;row<2;row++) {
        if (row==1 && t==0.) break;
        for (int i=0;i<6;i++) {
            float4 b=nyBlocks[i];
            float z=(b.w+float(row)-t)/b.w;
            if (z<=.12) continue;
            if (row==1) {
                float limit=i==4 ? 820.:i==1 ? 1561.:(i==3 || i==5) ? 1458.:1185.;
                if (i==1 ? pt.x<limit : pt.x>limit) continue;
            }
            float2 focus=i==0 ? float2(1400.,416.):i==1 ? float2(1352.,384.):
                         i==2 ? float2(1498.,440.):i==3 ? float2(1610.,392.):
                         i==4 ? float2(1127.,473.):float2(1801.,391.);
            float2 q=focus+(pt-focus)*z+drift/b.w;
            if (q.y<b.z-131. || q.x<b.x-32. || q.x>b.y+32.) continue;
            float corner=i==0 ? 746.:i==1 ? 1691.:i==2 ? 898.:i==3 ? 1368.:i==4 ? 568.:1266.;
            float span=(i==1 ? b.x:b.y)-corner;
            if ((q.x-corner)*span>0.) {
                float d=i==0 ? .029:i==1 ? .012:i==2 ? .036:.024;
                float denom=span*(1.+d)-(pt.x-corner)*d;
                if (denom*span<=0.) continue;
                float u=(q.x-corner)/denom;
                if (u>1.+aa/abs(span)) continue;
                q=(q+pt*(d*u))/(1.+d*u);
            }
            float side=min(q.x-b.x,b.y-q.x);
            if (side< -aa) continue;
            float roof=nyRoof(i,q.x), h=q.y-roof;
            if (h < -16.) continue;
            float top=i==0 ? 653.:i==1 ? 584.:i==2 ? 606.:i==3 ? 665.:i==4 ? 496.:roof+3.;
            if (q.y>top+aa) return float3(smoothstep(-aa,aa,side),0.,0.);
            float inside=smoothstep(-aa,aa,side);
            float cover=inside*smoothstep(-aa,aa,h);
            float grain=field(float2(q.x*.077,float(i)+.4),32.);
            float cap=cover*(1.-smoothstep(top-2.-aa,top+aa,q.y))*(.63+.37*grain);
            // Rooftop mechanical penthouses: leave their vertical panels
            // exposed. Test in slab coordinates as the camera passes.
            bool plant=(i==1 && ((q.x>1725. && q.x<1772.) || (q.x>1879. && q.x<1909.))) ||
                       (i==2 && q.x>832. && q.x<865.) || (i==3 && q.x>1355. && q.x<1387.);
            if (plant && h>0.) {
                float u=saturate(h/(top-roof));
                float panel=h/(u+(1.-u)*z);
                cap*=1.-.92*smoothstep(3.,6.,panel);
            }
            float lift=0.;
            if (snow*wind>.01 && h<0. && p.city.w<.5) {
                float dir=p.sz.z<0. ? -1.:1.;
                float stream=field(float2((q.x+dir*h*2.)*.032-dir*p.clock.x*.8,h*.14),16.);
                lift=inside*smoothstep(-16.,-2.,h)*(1.-smoothstep(-3.,0.,h))*stream*stream*smoothstep(0.,.25,abs(p.sz.z));
            }
            if (h>=0. || lift>0.) return float3(cover,cap,lift);
        }
    }
    return 0.;
}

float3 newyorkWeather(float2 uv, float3 rgb, texture2d<float> photo, constant Params &p, bool night, bool dark) {
    float rain=max(p.sz.x,p.sz.y*.68), snow=p.wx.z;
    float wind=max(p.sz.w,p.wx.w);
    float cloud=p.wx.x, fog=p.wx.y;
    if (max(max(cloud,fog),max(max(rain,snow),wind))<=0.) return rgb;
    float2 pt=manhattanPlate(uv,manhattanTrim(p));
    float x=pt.x,y=pt.y;
    if (y<64.) return rgb;
    float3 roof=0.;
    if (rain+snow>0. || (dark && (cloud+fog)>0. && y>486. && (abs(x-1431.)<37. || abs(x-1820.)<48.)))
        roof=nyWxRoof(pt,p,wind,snow);

    // Low harbor haze behind the stone setbacks. The second, more
    // distant spire remains in the bank. Preserve points of warm light.
    float towerWidth=y<133. ? 6.:y<174. ? 12.:y<211. ? 19.:y<231. ? 30.:
                     y<268. ? 38.:y<(dark ? 324.:325.) ? 45.:y<596. ? 49.:61.;
    float tower=1.-smoothstep(towerWidth-2.,towerWidth+5.,abs(x-1510.));
    float mist=saturate(.50*fog+.23*snow+.16*rain+.07*cloud+.055*wind);
    if (y>208. && y<588.) {
        float travel=p.clock.x/15.;
        float2 cell=float2(x*.005,y*.017);
        float air=mix(field(cell+float2(travel,0.),8.),field(cell-float2(travel,0.),8.),
                      smoothstep(-.25,.25,p.sz.z));
        float band=gaussian((y-379.-(air-.5)*54.)/91.)*smoothstep(208.,288.,y)*(1.-smoothstep(485.,588.,y));
        float depth=band*(1.-.94*tower)*(1.-roof.x*smoothstep(0.,.12,rain+snow))*(.68+.46*air);
        float3 haze=night ? float3(.255,.307,.411):dark ? float3(.48,.46,.54):
                    p.city.y==3. ? float3(.74,.745,.78):float3(.73,.797,.85);
        float keep=dark ? 1.-.73*smoothstep(.35,.9,rgb.r):1.;
        rgb=mix(rgb,haze,mist*depth*keep);
    }
    float damp=saturate(.73*rain+.50*fog+.62*snow+.18*cloud);
    if (dark && damp>0.) {
        // Diffuse the photographed crown and the two exposed avenue cuts.
        float glow=gaussian((x-1510.)/62.)*gaussian((y-274.)/87.)*(1.-.78*tower);
        float avenue=gaussian((x-(1436.-.031*(y-558.)))/10.)*smoothstep(486.,569.,y)*(1.-smoothstep(639.,684.,y));
        if (p.cinema.x>.5 && x>1683. && x<1956.)
            avenue+=gaussian((x-(1824.-.034*(y-558.)))/(6.+.045*max(0.,y-558.)))*smoothstep(569.,600.,y);
        float lamp=smoothstep(.24,.73,rgb.r)*smoothstep(.015,.23,rgb.r-rgb.b);
        float street=avenue*(1.-roof.x)*(.32+.68*lamp);
        rgb+=(1.-rgb)*float3(1.,.62,.26)*damp*(.22*glow+.31*street+.10*lamp*smoothstep(310.,430.,y));
    }
    if (roof.y+roof.z>0.) {
        float3 frost=night ? float3(.57,.64,.76):dark ? float3(.74,.72,.78):float3(.94,.96,1.);
        float coat=snow*(.89*roof.y+.40*wind*roof.z);
        float wet=rain*roof.y*(1.-snow);
        rgb=mix(rgb,max(rgb,frost),coat);
        rgb=mix(rgb,dark ? float3(.47,.48,.58):float3(.61,.69,.77),.28*wet);
    }
    return saturate(rgb);
}
