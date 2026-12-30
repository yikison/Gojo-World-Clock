// Clear-sky distance in original plate pixels. The lower limit lies above
// low roofs and bridge cables. The two taller silhouettes use their own
// setbacks so every fragment of a wing or lamp disappears behind the stone.
float newyorkClearance(float2 px, bool dawn, bool night) {
    float x=px.x,y=px.y;
    float roof=338.;
    if(x>1384. && x<1458.)roof=x<1410. ? 322.:327.;
    if(x>1551. && x<1580.)roof=318.;
    float clearance=roof-y;

    if(x>1448. && x<1572.) {
        float width=y<80. ? 2.4:
                    y<133. ? 6.1:
                    y<146. ? 8.7:
                    y<174. ? 11.8:
                    y<198. ? 15.9:
                    y<211. ? 22.3:
                    y<231. ? 31.4:
                    y<267. ? 39.7:47.6;
        if(night && y>=102. && y<205.)width=max(width,y<132. ? 11.:y<174. ? 17.7:20.);
        if(night && y>307.)width=max(width,54.);
        float tower=max(33.-y,abs(x-1510.6)-width);
        clearance=min(clearance,tower);
    }
    if(x>1632. && x<1669.) {
        float width=y<274. ? (night ? 4.1:1.9):y<283. ? 8.2:13.1;
        float tower=max((night ? 229.:234.)-y,abs(x-(dawn ? 1650.5:1649.7))-width);
        clearance=min(clearance,tower);
    }
    return clearance;
}

// Tapered segments in longitudinal coordinates, with sub-point edge coverage.
float newyorkPart(float2 q,float4 ends,float2 radii,float aa) {
    float2 e=ends.zw-ends.xy;
    float u=saturate(dot(q-ends.xy,e)/dot(e,e));
    float d=length(q-ends.xy-u*e)-mix(radii.x,radii.y,u);
    return 1.-smoothstep(-aa,aa,d);
}

float3 newyorkAircraft(float3 rgb,float2 d,float2 points,float4 route,float size,float visible,
                       float elapsed,int leg,float2 center,constant Params &p) {
    bool dawn=p.city.y==3.,dusk=p.city.y==1.,night=p.city.y==2.;
    bool wide=leg==1 || leg==2 || leg==4,prop=leg==3;
    float2 span=(route.zw-route.xy)*points;
    float dir=sign(span.x);
    float slope=clamp(span.y/abs(span.x),-.090,.077);
    float2 q=float2(dir*d.x+slope*d.y,d.y-slope*dir*d.x)*rsqrt(1.+slope*slope)/size;
    float aa=.36/size;
    float fuselage=newyorkPart(q,float4(-.26,0.,.375,0.),float2(.048,wide ? .064:.056),aa);
    fuselage=max(fuselage,newyorkPart(q,float4(.37,0.,.478,.014),float2(.056,.022),aa));
    fuselage=max(fuselage,newyorkPart(q,float4(-.265,0.,-.479,-.035),float2(.049,.014),aa));
    float fin=newyorkPart(q,float4(-.358,-.031,-.462,prop ? -.224:-.195),float2(.065,.023),aa);
    float stab=prop ? newyorkPart(q,float4(-.491,-.218,-.342,-.219),float2(.015,.023),aa)
                    : newyorkPart(q,float4(-.365,-.017,-.491,.042),float2(.029,.014),aa);
    float2 tip=prop ? float2(-.064,.146):wide ? float2(-.318,.173):float2(-.226,.188);
    float2 root=prop ? float2(.018,-.049):float2(.024,.008);
    float2 opposite=float2(tip.x+.033,-tip.y);
    float wing=newyorkPart(q,float4(root,tip),float2(.068,.017),aa);
    float back=newyorkPart(q,float4(root,opposite),float2(.054,.014),aa);
    if(leg==0)wing=max(wing,newyorkPart(q,float4(tip,tip+float2(-.014,-.064)),float2(.016,.012),aa));
    float engine=newyorkPart(q,float4(.018,.078,.099,.078),float2(.031,wide ? .048:.036),aa);
    if(prop)engine=max(engine,.47*newyorkPart(q,float4(.11,-.092,.11,.146),float2(.018),aa));
    float shape=max(max(max(fuselage,fin),stab),max(max(back,wing),engine));

    float side=dawn ? -1.:dusk ? 1.:clamp((p.sun.x-center.x)*2.,-1.,1.);
    float shoulder=1.-smoothstep(-.045,.038,q.y-.060*q.x*dir*side);
    float3 shadow=night ? float3(.053,.069,.094):dusk ? float3(.073,.084,.116):float3(.130,.170,.215);
    float3 light=night ? float3(.174,.201,.257):dusk ? float3(.308,.216,.179):
                 dawn ? float3(.640,.463,.328):float3(.590,.633,.668);
    float shine=shoulder*(.72+.25*max(0.,side*dir*q.x*2.));
    float3 metal=mix(shadow,light,shine)*(1.-.24*engine-.12*wing);
    float haze=leg==2 ? (night ? .13:.27):.06;
    float3 plane=mix(rgb,mix(metal,rgb,haze),shape);
    if(dusk || night) {
        float flash=gaussian((fract(.87*elapsed+.24)-.50)/.068);
        float3 red=float3(1.,.044,.018),green=float3(.047,.92,.39);
        float near=spot(q,tip,float2(.65/size));
        float far=spot(q,opposite,float2(.49/size));
        float white=spot(q,float2(-.463,-.040),float2(.66/size));
        float beacon=spot(q,float2(-.026,.036),float2(.39/size));
        plane+=(night ? 1.:.56)*((dir>0. ? green:red)*near*.63+(dir>0. ? red:green)*far*.24
              +float3(.88,.94,1.)*white*(.28+.81*flash)+red*beacon*flash*.28);
    }
    return mix(rgb,saturate(plane),visible);
}

// Traced from the four registered 2048 x 768 originals. Distances are in
// repeat lengths along the flight path, not surveyed Manhattan coordinates.
// x limits, height of parapet, distance to its front plane.
constant float4 nyBlocks[] = {
    float4(663.,777.,651.,.35), float4(1683.,1956.,582.,.51),
    float4(747.,937.,603.,.62), float4(1297.,1394.,655.,.72),
    float4(447.,601.,494.,.81), float4(1176.,1298.,570.,.94)
};

float nyRoof(int i,float x) {
    if(i==0)return x<708. ? 652.-.26*(x-663.) : 640.+.045*(x-708.);
    if(i==1) {
        float roof=567.+.012*(x-1683.)+max(0.,x-1939.)*.90;
        if(x>1725. && x<1772.)roof-=6.;
        if(x>1879. && x<1909.)roof-=4.;
        return roof;
    }
    if(i==2) {
        float roof=590.+abs(x-827.)*.045+max(0.,800.-x)*.19;
        return x>832. && x<865. ? 586.:roof;
    }
    if(i==3)return x>1355. && x<1387. ? 640.:647.+.081*(x-1297.);
    if(i==4)return min(493.,479.+.15*abs(x-540.));
    float distance=abs(x-1237.);
    return distance<14. ? 460.:distance<22. ? 480.:distance<37. ? 492.:
           distance<49. ? 535.:distance<55. ? 568.:577.;
}

// Fill the newly exposed lots with side walls and roofs from the same
// exposure. Keep the existing gaps and extend individual window runs only,
// never repeat a whole tower, mechanical floor, parapet or roof.
float2 nyBehind(int i,float2 p) {
    float x=p.x,y=p.y;
    if(i==0) {
        if(x<703.)return float2(646.+(x-663.)*.37,575.+(y-640.)*.87);
        return float2(953.+(x-703.)*.75,608.+(y-640.)*.95);
    }
    if(i==1) {
        float depth=y-558.;
        float avenue=1824.-.034*depth;
        float width=6.+.045*depth;
        // Extend the one visible avenue, with the bordering roofs at
        // different depths. Do not drag the rooftop below the road into it.
        if(abs(x-avenue)<width) {
            return float2(1436.-.031*depth+(x-avenue)*9./width,540.+.605*depth);
        }
        if(x<1751.) {
            if(y<579.)return float2(1701.+(x-1683.)*.76,543.+depth);
            if(x<1737.)return float2(1369.+(x-1683.)*.70,485.+fmod(y-579.,120.));
            return float2(1407.+(x-1737.)*.91,485.+fmod(y-579.,120.));
        }
        if(x<avenue) {
            if(y<594.)return float2(1579.+x-1751.,470.+depth);
            return float2(110.+(x-1751.)*1.05,606.+.89*(y-594.));
        }
        if(x<1907.) {
            if(y<585.)return float2(1843.+(x-1824.)*.80,499.+depth);
            if(y<600.)return float2(925.+(x-1824.)*.56,517.+.85*(y-585.));
            if(x<1871.)return float2(926.+(x-1800.)*.48,529.+fmod(y-600.,51.));
            return float2(959.+(x-1871.)*.30,529.+fmod(y-600.,51.));
        }
        if(y<589.)return float2(1968.+(x-1907.),502.+depth);
        return float2(9.+(x-1907.)*1.47,581.+.92*(y-589.));
    }
    if(i==2) {
        if(x<820.) {
            if(y<618.)return float2(710.+(x-747.)*.93,543.+y-580.);
            return float2(182.+(x-747.)*.78,497.+.82*(y-618.));
        }
        if(x<896.)return float2(x,524.+fmod(y-582.,59.));
        return float2(927.+(x-896.)*.69,531.+fmod(y-580.,51.));
    }
    if(i==3) {
        if(x<1343.)return float2(1119.+(x-1297.),565.+(y-635.)*.91);
        return float2(637.+(x-1343.)*1.10,559.+(y-632.)*.89);
    }
    if(i==4) {
        if(y<511.)return float2(694.+(x-447.)*.76,432.+(y-476.));
        if(x<504. && y<531.)return float2(187.+(x-447.)*.91,496.+y-511.);
        if(x<504.)return float2(187.+(x-447.)*.91,519.+fmod(y-531.,34.));
        if(x<568.)return float2(298.+(x-504.)*1.13,511.+.81*(y-511.));
        return float2(368.+(x-568.)*.94,511.+.66*(y-511.));
    }
    if(x<1216.) {
        if(y<487.)return float2(1187.+.70*(x-1176.),min(y,482.));
        return float2(1020.+.86*(x-1176.),602.+fmod(y-487.,81.));
    }
    if(x<1281.) {
        if(y<516.)return float2(1217.+(x-1216.)*.94,435.+fmod(y-458.,22.));
        return float2(306.+(x-1216.)*1.34,537.+fmod(y-516.,139.));
    }
    return float2(1291.+(x-1281.),486.+fmod(y-458.,146.));
}

// Vertical courses are sampled only from unobstructed parts of each
// facade. Preserve roof objects at their own altitude throughout the pass.
float2 nyFacade(int i,float2 q) {
    if(i==0 && q.x>=747. && q.y>726.) {
        q.y=670.+fmod(q.y-726.,56.);
        return q;
    }
    if(i==2) {
        if(q.x<777. && q.y>nyRoof(0,q.x))q.x+=47.;
        if(q.x<847. && q.y>701.)q.y=646.+fmod(q.y-701.,55.);
    }
    float bottom=767.;
    float floors=i==0 ? 43.:i==1 ? 84.:i==2 ? 92.:i==3 ? 78.:i==4 ? 148.:135.;
    if(q.y>bottom) {
        float start=i==0 ? 669.:i==2 ? 642.:i==4 ? 525.:bottom-floors;
        q.y=start+fmod(q.y-bottom,floors);
    }
    return q;
}

float3 nyCityBlocks(float3 base,float2 p,texture2d<float> photo,constant Params &params) {
    if(params.cinema.x<.5)return base;
    float progress=fract(params.clock.x/60.);
    if(progress==0.)return base;
    // The tiny water tank in front of the two adjoining offices has its
    // own silhouette. Let the nearer buildings move behind its parapet.
    if(p.x>=758. && p.x<847.) {
        float top=p.x<765. ? 745.:p.x<789. ? 727.:p.x<822. ? 702.:p.x<840. ? 727.:758.;
        if(p.y>=top)return base;
    }
    float trim=manhattanTrim(params);
    float aa=clamp(.55*2048.*params.crop.z/(params.tile.x*params.cinema.y),.45,2.);
    // Each row starts behind a traced silhouette on the plate. Offsets
    // encode the change of street heading between successive blocks.
    float bank=sin(tau*progress);
    float2 drift=float2(14.*bank*bank,3.*bank*bank);
    float3 color=base;
    // Remove the original silhouettes before drawing the moving foreground.
    for(int i=0;i<6;i++) {
        float4 b=nyBlocks[i];
        if(p.x<b.x || p.x>=b.y || p.y<nyRoof(i,p.x))continue;
        color=photo.sample(linearEdge,manhattanUV(nyBehind(i,p),trim)).rgb;
        break;
    }

    // Far-to-near visibility. Each block is followed by another a full
    // flight length behind, so no reverse motion is needed at the join.
    for(int row=1;row>=0;row--) {
        for(int i=5;i>=0;i--) {
            float4 b=nyBlocks[i];
            float z=(b.w+float(row)-progress)/b.w;
            if(z<=.12)continue;
            if(row==1) {
                float boundary=i==4 ? 820.:i==1 ? 1561.:(i==3 || i==5) ? 1458.:1185.;
                if(i==1 ? p.x<boundary:p.x>boundary)continue;
            }
            float2 focus=i==0 ? float2(1400.,416.):i==1 ? float2(1352.,384.):
                         i==2 ? float2(1498.,440.):i==3 ? float2(1610.,392.):
                         i==4 ? float2(1127.,473.):float2(1801.,391.);
            float2 q=focus+(p-focus)*z+drift/b.w;
            if(q.y<b.z-115.)continue;
            // Intersect the receding side before testing the outer silhouette.
            // A point on that plane has distance b.w * (1 + depth * u).
            // Solve for the wall coordinate u, then project back into the
            // source camera. At z=1 this is the identity on both faces.
            float corner=i==0 ? 746.:i==1 ? 1691.:i==2 ? 898.:
                         i==3 ? 1368.:i==4 ? 568.:1266.;
            float span=(i==1 ? b.x:b.y)-corner;
            float depth=i==0 ? .029:i==1 ? .012:i==2 ? .036:.024;
            if((q.x-corner)*span>0.) {
                float denominator=span*(1.+depth)-(p.x-corner)*depth;
                if(denominator*span<=0.)continue;
                float u=(q.x-corner)/denominator;
                if(u>1.+aa/abs(span))continue;
                q=(q+p*(depth*u))/(1.+depth*u);
            }
            if(q.x<b.x-aa || q.x>b.y+aa)continue;
            float roof=nyRoof(i,q.x);
            float edge=min(min(q.x-b.x,b.y-q.x),q.y-roof);
            if(edge < -aa)continue;
            float alpha=smoothstep(-aa,aa,edge);
            // Do not leave the original silhouette exposed along subpixel edges.
            if(abs(z-1.)<.015)alpha=mix(step(0.,edge),alpha,smoothstep(0.,.015,abs(z-1.)));

            // Intersect shallow roof slabs separately. A horizontal surface
            // foreshortens more rapidly than the face below the parapet.
            float slab=i==0 ? 653.:i==1 ? 584.:i==2 ? 606.:i==3 ? 665.:i==4 ? 496.:roof;
            if(q.y<slab && slab>roof+2.) {
                float u=(q.y-roof)/(slab-roof);
                q.y=roof+(slab-roof)*u/(u+(1.-u)*z);
            }
            // Preserve the exact opening sample where the original faces overlap.
            float2 samplePoint=nyFacade(i,q);
            float3 face=photo.sample(linearEdge,manhattanUV(samplePoint,trim)).rgb;
            if(abs(z-1.)<.02 && any(samplePoint!=q)) {
                float3 native=photo.sample(linearEdge,manhattanUV(q,trim)).rgb;
                face=mix(native,face,smoothstep(0.,.02,abs(z-1.)));
            }
            color=mix(color,face,alpha);
        }
    }
    return color;
}

float3 newyorkScene(float2 uv,float3 rgb,float3 raw,texture2d<float> photo,texture2d<float> sky,
                    texture2d<float> fleet,constant Params &p,float phase,float wind,bool night,bool dark) {
    bool dawn=p.city.y==3.,dusk=p.city.y==1.;
    float trim=manhattanTrim(p);
    float2 plate=manhattanPlate(uv,trim);
    // Keep the shared, plate-space sky behind the Manhattan camera and aircraft.
    if(plate.y>=414.)return nyCityBlocks(rgb,plate,photo,p);
    if(p.city.w>0. || plate.y>=339.)return rgb;

    float t=120.*phase;
    int leg=t<23.5 ? 0:t<44.5 ? 1:t<67.5 ? 2:t<94. ? 3:4;
    float4 timing=leg==0 ? float4(1.1,20.8,10.8,.055):
                  leg==1 ? float4(24.7,18.5,12.5,-.045):
                  leg==2 ? float4(45.0,20.5,8.5,-.075):
                  leg==3 ? float4(68.8,23.7,9.4,.035):float4(95.4,22.7,10.4,.056);
    float elapsed=t-timing.x;
    if(elapsed<=0. || elapsed>=timing.y)return rgb;
    float4 route;
    if(leg==0)route=dusk ? float4(1.038,.234,-.045,.303):float4(1.038,.304,-.045,.192);
    else if(leg==1)route=p.crop.y>.067 ? float4(-.046,.242,1.043,.273):float4(-.046,.075,1.043,.123);
    else if(leg==2)route=float4(1.029,dusk ? .326:.338,.570,.443);
    else if(leg==3)route=dusk ? float4(-.033,.360,1.038,.216):float4(-.033,.388,1.038,.143);
    else route=float4(1.041,.198,-.039,.320);
    float u=elapsed/timing.y;
    float denom=1.+timing.w*(1.-u);
    float2 center=mix(route.xy,route.zw,u/denom);
    if(any(abs(plate/manhattanSize-center)>float2(.065,.088)))return rgb;

    float2 points=p.tile.xy/(p.crop.zw*(1.-trim));
    float size=timing.z*clamp(.90+.10*points.x/420.,.96,1.20)/denom;
    float2 d=(manhattanFarRay(plate,p)/manhattanSize-center)*points;
    if(any(abs(d)>size*float2(.72,.46)))return rgb;
    float gap=newyorkClearance(plate,dawn,night);
    float aa=clamp(.75*manhattanSize.x/(points.x*p.cinema.y),.65,2.1);
    float visible=smoothstep(0.,aa,gap)*soft(elapsed,0.,timing.y,.63);
    if(visible<.001)return rgb;
    return newyorkAircraft(rgb,d,points,route,size,visible,elapsed,leg,center,p);
}
