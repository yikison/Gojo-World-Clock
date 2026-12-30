// Crown contours every four pixels in the normalized photo coordinate system.
// Separate rows for day, dusk, night (359 high) and morning.
// Each entry stores top minus 232 in the low seven bits and depth to dense leaves in the remaining bits.
constant ushort szTreeLine[4][257]={
    // day
    {
        442,443,447,447,443,442,443,447,447,446,447,1857,1730,451,450,451,454,452,452,453,453,455,455,455,
        454,454,458,456,458,458,459,462,461,463,462,462,456,456,457,458,455,963,577,447,451,451,455,451,
        453,454,454,456,458,459,459,460,464,466,465,464,466,846,1101,457,453,451,447,446,445,446,447,446,
        441,436,434,434,437,436,440,2489,442,443,440,439,439,436,437,442,443,447,451,456,457,458,456,455,
        461,461,458,455,453,1732,451,451,582,1606,455,456,1990,456,1098,464,465,467,466,460,460,459,458,1345,
        1090,830,2877,446,2362,3130,3129,2872,442,440,441,442,2870,2871,952,825,447,447,447,445,446,451,451,449,
        449,452,459,458,457,455,454,457,459,458,459,462,465,467,466,462,460,1092,450,447,444,1467,441,440,
        2359,440,440,440,440,441,446,451,451,454,452,451,450,835,450,451,449,450,453,581,455,455,709,455,
        453,455,456,455,453,455,458,712,840,587,580,452,451,451,452,454,583,1991,1480,1353,1604,963,1206,2869,
        2870,694,1722,947,2089,423,421,803,1315,415,418,1687,1813,1813,2198,2710,2835,2197,404,1683,2066,2066,2191,1681,
        2070,2070,1941,419,415,416,416,417,1302,1558,1432,408,1561,409,1436,1563,411,
    },
    // dusk
    {
        440,444,445,3005,442,440,442,447,446,445,445,448,449,449,449,450,452,450,449,452,453,455,455,455,
        454,454,455,456,457,457,457,461,463,462,461,586,455,455,457,458,458,1472,447,448,450,454,457,451,
        452,459,453,460,458,457,458,716,465,465,465,464,465,466,467,1352,1733,449,446,446,444,446,447,2749,
        439,434,433,433,435,435,2487,441,442,442,438,438,437,436,1076,441,442,445,453,456,458,455,453,1094,
        462,460,457,454,581,451,451,456,1605,453,453,1736,582,457,969,464,465,467,468,459,459,459,459,1089,
        1470,3005,3130,2363,2362,3129,3130,3003,3130,439,1975,440,566,438,2485,824,1471,447,445,444,445,451,450,447,
        447,449,458,457,456,455,454,456,459,458,457,462,465,465,465,462,1092,449,1088,447,446,2619,2745,1592,
        2230,2231,2487,1719,824,2105,1470,1472,710,453,451,704,1216,457,456,451,452,452,455,456,455,455,455,459,
        456,455,452,453,454,455,456,459,588,1224,452,452,834,450,450,1607,1735,1733,2117,1733,1859,1729,3128,3122,
        3125,437,438,1845,423,421,420,676,1695,2719,544,418,1812,2963,2068,2455,2834,2579,1300,417,417,417,418,418,
        421,419,421,423,415,540,416,418,416,1558,1174,1047,1942,1944,1563,412,413,
    },
    // night
    {
        441,3130,2878,3133,3129,3001,3004,2750,2366,2237,2236,2752,2112,3137,3137,706,453,2627,1219,2629,454,454,1094,454,
        453,458,1226,460,460,2251,463,462,465,589,976,1871,3143,1867,2504,1994,3010,1472,2496,1989,2499,455,1992,2499,
        1100,3142,839,2633,842,3145,2891,2256,467,594,1616,1361,468,468,1481,2756,452,831,1599,444,3134,960,2238,1209,
        2356,2227,1846,566,2611,440,568,569,443,440,2231,3001,1716,693,442,826,1600,456,455,456,458,714,461,717,
        1230,1738,1480,1989,1735,1863,2631,980,1489,468,853,469,469,469,469,468,1876,1236,2894,2896,3147,1347,3008,1600,
        2878,2750,3134,3131,3131,2877,2876,2876,3003,3003,3129,2871,3127,2366,2111,2750,2878,2496,1478,966,964,452,1091,1218,
        711,459,458,457,2887,3142,3144,2382,2384,2890,2891,2384,467,467,3150,2512,843,2377,1351,2494,2111,2872,2745,2870,
        2105,1593,2488,2103,2745,2492,1858,1347,710,2883,709,1739,1996,584,453,455,1733,709,457,1609,1225,458,2251,460,
        1228,458,584,455,582,458,459,463,465,463,462,591,590,719,468,469,471,597,468,468,1860,1860,2241,2622,
        2492,2747,2108,1842,3114,1192,1959,2854,1568,2592,672,3099,923,1691,2071,2456,1946,1689,1176,1813,1939,1940,1555,919,
        1816,1561,1560,418,2211,419,418,417,1047,1562,1178,409,1561,412,1309,1182,419,
    },
    // morning
    {
        314,1979,3006,3133,2876,3128,442,447,446,446,446,449,449,451,450,452,453,451,452,454,454,455,456,455,
        454,455,457,456,458,458,459,461,461,463,463,463,455,456,457,458,459,1218,576,449,451,455,457,451,
        836,457,454,460,458,458,458,466,465,466,466,464,466,467,469,1352,1860,449,446,446,444,445,445,447,
        567,434,1074,432,435,435,2614,442,442,442,438,436,436,435,821,441,442,450,451,457,457,455,454,1222,
        462,460,458,452,453,1349,451,451,1733,452,1989,1863,454,456,842,464,465,466,467,459,458,1226,1099,1218,
        448,2878,3132,3133,2490,3129,3129,3127,440,439,3128,441,2743,439,2358,952,447,446,446,444,701,451,450,448,
        447,450,836,456,455,454,454,455,450,449,449,450,1095,1096,968,457,456,449,1089,447,443,2746,1720,1847,
        438,438,439,1719,439,2359,573,1215,453,451,450,450,451,450,449,448,449,449,449,1086,445,449,449,449,
        448,452,576,450,453,453,455,456,457,455,451,450,450,449,450,454,452,449,447,446,449,449,437,436,
        2228,436,439,1454,423,421,420,674,2207,2846,417,540,1812,2963,2580,2582,2705,2577,2068,1814,418,417,419,422,
        799,422,421,421,416,414,416,417,417,1175,1430,1430,1560,1817,1563,412,412,
    },
};

// Use the outer contour for the reach of a branch and the inner contour
// to keep holes between its sprays open to the stationary buildings.
float2 szCrown(float x, int part) {
    float s=clamp(x*.25,0.,255.999);
    int i=int(s);
    uint a=szTreeLine[part][i], b=szTreeLine[part][i+1];
    float ya=232.+float(a&127u),yb=232.+float(b&127u);
    return mix(float2(ya,ya+float(a>>7)),float2(yb,yb+float(b>>7)),fract(s));
}

// Each grove has a measured centre, shoulder, trunk foot and tip travel.
// The small shrubs behind the large trees get a shorter lever and stroke.
constant float4 szGroves[]={
    {0.,292.,347.,3.2}, {89.,298.,350.,3.1}, {162.,296.,351.,4.5},
    {216.,307.,354.,3.5}, {294.,283.,353.,6.3}, {338.,285.,352.,7.3},
    {402.,295.,354.,5.3}, {452.,309.,354.,4.2}, {519.,288.,357.,10.4},
    {573.,297.,352.,6.8}, {623.,307.,352.,5.8}, {670.,287.,356.,11.0},
    {721.,297.,351.,7.6}, {777.,302.,356.,6.4}, {818.,300.,356.,7.4},
    {856.,289.,358.,9.2}, {889.,266.,366.,11.6}, {925.,250.,367.,14.2},
    {956.,255.,366.,12.6}, {992.,255.,370.,12.9}, {1024.,262.,371.,11.2},
};

float2 szBranch(float2 q, float phase, float wind, float zoom, bool eco, float4 weather) {
    int low=0,high=int(sizeof(szGroves)/sizeof(szGroves[0]))-1;
    while(high-low>1) {
        int mid=(low+high)/2;
        if(q.x<szGroves[mid].x) high=mid;
        else low=mid;
    }
    float4 a=szGroves[low], b=szGroves[high];
    float lane=smoothstep(a.x,b.x,q.x);
    float4 grove=mix(a,b,lane);
    float lever=saturate((grove.z-q.y)/(grove.z-grove.y));
    float limb=lever*(.36+.64*lever);
    float twig=lever*lever;

    // Advect the same pressure wave west across the photo. Different
    // exposure and a slight delay between crown and stem soften each hit.
    float t=tau*(phase+(q.x-1024.)/20400.);
    float angle=21.*t+.28*sin(9.*t+.45)+.17*cos(grove.x*.028)+.23*lever;
    float gust=.71+.21*sin(7.*t+.61)+.08*cos(13.*t-1.3);
    float load=smoothstep(-.45,.87,sin(angle))*gust;
    float rebound=.27*smoothstep(.15,.93,-sin(angle-.38));
    float bend=load-rebound;
    float fork=.134*sin(37.*t+.046*q.x-.039*q.y);
    float spray=.083*sin(73.*t-.031*q.x-.057*q.y);
    if(!eco) spray+=.047*sin(111.*t+.066*q.x+.076*q.y);
    float dx=-limb*bend+twig*(fork+spray);
    if(weather.w>.001 || weather.x>.001) {
        float side=weather.z;
        float push=weather.w;
        float direction=side/sqrt(.045+side*side);
        float wave=tau*(phase*43.-side*(q.x-910.)/550.-.22+.069*sin(phase*tau*13.));
        float attack=smoothstep(-.62,.86,sin(wave+.22*lever));
        float burst=.80+.15*sin(phase*tau*17.+.86)-.05*cos(wave*2.);
        float pull=direction*(.15+1.27*attack*burst);
        float recoil=.28*sin(wave-.78+.5*lever);
        float flutter=sin(phase*tau*89.+grove.x*.051-q.y*.039);
        float swing=limb*(pull+recoil)+twig*(fork+spray+.127*flutter);
        dx=mix(dx,swing,max(push,.55*weather.x));
        dx=clamp(dx,-1.48,1.48);
    }
    float across=clamp((q.x-grove.x)/max(grove.z-q.y,18.),-.27,.27);
    float dy=dx*across+.11*limb*load+twig*(.06*fork-.22*spray);
    float scale=grove.w*(.88+.34*wind)*mix(1.,.68,smoothstep(.57,1.12,zoom));
    return float2(dx,dy)*scale*(eco ? .93 : 1.);
}

// Match the greens in the four source plates without interpreting lit
// office windows or blue-grey glass as moving leaves.
float szLeafMatte(float2 q, float2 crown, float3 rgb, int part) {
    float gb=rgb.g-rgb.b,gr=rgb.g-rgb.r;
    float amount;
    if(part==0) {
        amount=smoothstep(-.025,.055,gb)*smoothstep(.004,.025,gr);
    } else if(part==1) {
        amount=smoothstep(-.054,-.008,gb)*smoothstep(-.009,.022,gr);
        amount*=1.-smoothstep(.35,.44,rgb.g);
    } else if(part==2) {
        amount=smoothstep(-.011,.026,gb)*smoothstep(.001,.028,gr);
        amount*=1.-smoothstep(.27,.34,rgb.g);
    } else {
        amount=smoothstep(-.064,-.015,gb)*smoothstep(-.008,.026,gr);
        amount*=1.-smoothstep(.43,.53,rgb.g);
    }
    float fringe=smoothstep(-3.5,.8,q.y-crown.x);
    float interior=smoothstep(-.5,4.,q.y-crown.y);
    // The night plate has a few bright panes in deep gaps between twigs.
    float panes=part==2 ? smoothstep(.16,.30,rgb.g)*smoothstep(.008,.048,-gr) : 0.;
    interior*=1.-panes*(1.-smoothstep(14.,25.,q.y-crown.x));
    return mix(fringe*amount,1.,interior);
}

// Only an area just uncovered by a moving twig needs a background donor.
// Keep the same x on the facade so vertical mullions do not travel with it.
float3 szFixedBehind(texture2d<float> photo, float2 q, float2 size, float2 crown,
                     float3 source, float leaf, int part) {
    if(leaf<.001) return source;
    float y=min(q.y,crown.x-1.8);
    float3 edge=photo.sample(linearEdge,float2(q.x,y)/size).rgb;
    float3 above=photo.sample(linearEdge,float2(q.x,y-2.7)/size).rgb;
    float3 far=photo.sample(linearEdge,float2(q.x,y-5.5)/size).rgb;
    float3 median=clamp(edge,min(above,far),max(above,far));
    float diffuse=smoothstep(-.5,6.,q.y-crown.x);
    float3 behind=mix(edge,median,.7*diffuse);
    // Diffuse a bright window row over the tiny newly revealed area.
    // The original row itself stays in place above the tree.
    if(part==2 || part==1) {
        float3 luma=float3(.24,.64,.12);
        float3 shadow=dot(above,luma)<dot(far,luma) ? above : far;
        float glare=smoothstep(.025,.12,dot(behind-shadow,luma));
        behind=mix(behind,shadow,diffuse*glare*(part==2 ? .86 : .50));
    }
    if(leaf>.999) return behind;
    // Bounds keep the implied premultiplied tree colour in gamut. At zero
    // displacement, removal and recomposition of the original matte cancel.
    float open=max(.001,1.-leaf);
    behind=mix(source,behind,smoothstep(.02,.48,leaf));
    return clamp(behind,max(0.,(source-leaf)/open),min(1.,source/open));
}

float3 szWindTree(float2 q, float2 size, float3 raw, texture2d<float> photo,
                  constant Params &p, float phase, float wind, int part) {
    float2 crown=szCrown(q.x,part);
    if(q.y<crown.x-25.) return raw;
    bool eco=p.city.w>0.;
    float zoom=p.tile.x/(p.crop.z*size.x);
    float4 force=p.sz;
    force.w=max(force.w,p.wx.w);
    float2 delta=szBranch(q,phase,wind,zoom,eco,force);
    float fringe=mix(part==2 ? .64 : .73,1.,smoothstep(-2.,22.,q.y-crown.x));
    float margin=smoothstep(1.,13.,min(q.x,size.x-q.x))*smoothstep(0.,5.,size.y-q.y);
    // Raise only exposed sprays into the passing gust. Keep the maximum
    // sample reach inside the measured crown envelope.
    fringe=mix(fringe,1.,.59*p.sz.w);
    float2 s=q-delta*fringe*margin;
    if(length(s-q)<.015) return raw;
    float2 sc=szCrown(s.x,part);
    float3 shifted=photo.sample(linearEdge,s/size).rgb;
    float current=szLeafMatte(q,crown,raw,part);
    float moving=szLeafMatte(s,sc,shifted,part);
    if(current<.001 && moving<.001) return raw;
    if(moving>.999) return shifted;
    float3 fixed=szFixedBehind(photo,q,size,crown,raw,current,part);
    float3 donor=szFixedBehind(photo,s,size,sc,shifted,moving,part);
    return shifted+(1.-moving)*(fixed-donor);
}

// Carry the photographed cloud residual along the projected wind. Whole
// turnovers preserve the seam and never sample past the existing roof mask.
float3 szCloud(texture2d<float> photo,texture2d<float> sky,float2 uv,float4 here,
               constant Params &p,float phase,float wind,bool night) {
    float3 calm=cloudLayer(photo,sky,uv,here,phase,wind,p.clock.y,night,p.breeze);
    float drive=max(max(p.sz.w,p.wx.w),max(p.sz.x*.85,p.wx.z*.65));
    if(drive<.001) return calm;
    float4 flow=p.breeze;
    flow.x=clamp(p.sz.z*1.4,-1.,1.);
    float fast=fract(phase*5.+.024*sin(tau*phase*11.));
    float3 blown=cloudLayer(photo,sky,uv,here,fast,wind,p.clock.y,night,flow);
    return mix(calm,blown,drive);
}

// The tower is on a nearer plane than the city behind it. Restore its
// contrast and the saturated treeline through the common distant haze.
float3 shenzhenWeather(float2 uv,float3 rgb,texture2d<float> photo,constant Params &p,bool night,bool dark) {
    float2 q=uv*float2(1024.,night ? 359.:360.);
    float crown=szCrown(q.x,int(p.city.y)).x;
    float canopy=smoothstep(-3.,13.,q.y-crown);
    float tower=soft(q.x,766.-min(11.,q.y*.065),781.+min(10.,q.y*.063),3.)*smoothstep(18.,43.,q.y);
    float wet=max(p.sz.x,p.wx.y), snow=p.wx.z;
    float3 source=photo.sample(linearEdge,uv).rgb;
    float lum=dot(source,float3(.24,.64,.12));
    float glass=tower*(1.-canopy)*(1.-smoothstep(.28,.72,lum));
    rgb=mix(rgb,source,glass*(.36*wet+.17*snow));
    float ledge=soft(q.y-crown,0.,6.,3.)*smoothstep(.045,.32,lum);
    float3 frost=night ? float3(.42,.49,.61):float3(.82,.86,.91);
    rgb=mix(rgb,frost,ledge*snow*snow*.46);
    rgb*=1.-canopy*(.09*wet+.065*p.wx.x);
    return rgb;
}

float3 shenzhenGlass(float2 q, float3 rgb, float3 raw, texture2d<float> photo, texture2d<float> sky,
                     constant Params &p, float phase, float wind, bool night, bool dark) {
    bool eco=p.city.w>0.,am=p.city.y==3.;
    bool twin=q.x<600.,side=q.x>781.;
    if((eco && (night || twin || side)) || (dark && twin) || (night && side))return rgb;
    float left=768.1-.009*(q.y-48.),right=777.+.010*(q.y-48.);
    float band=soft(q.y,48.,226.,9.),cap=am ? 5.:dark ? 4.:8.;
    float4 patch=float4(.628,.233,.701,.347);
    if(twin) {
        left=551.;right=564.;band=soft(q.y,182.,205.,4.);
        patch=float4(.473,.261,.531,.378);cap=am ? 3.:4.;
    } else if(side) {
        left=782.5+.024*(q.y-63.);right=785.+.028*(q.y-63.);
        band=soft(q.y,63.,202.,8.);patch=float4(.8,.328,.872,.419);cap=dark || am ? 6.:7.;
    } else if(night) {
        left=768.;right=777.;band=soft(q.y,47.,53.,1.5)+soft(q.y,78.,83.,1.5);
        patch=float4(.63,.223,.703,.345);cap=2.;
    }
    float mask=band*soft(q.x,left,right,1.25);
    float lum=dot(raw,float3(.24,.64,.12));
    mask*=1.-smoothstep(dark ? .43:.76,dark ? .56:.92,lum);
    if(dark)mask*=1.-smoothstep(.025,.105,raw.r-raw.b);
    if(mask<.001)return rgb;
    // Project the engine's photographic sky residual, never offset the facade.
    float s=eco || (right-left)*p.tile.x/p.crop.z/1024.<1.5 ? .5:(q.x-left)/(right-left);
    float2 st=float2(.5+(side ? -.4:.4)*(s-.5),.27+.46*(q.y/226.));
    float2 u=mix(patch.xy,patch.zw,st);
    float4 here=sky.sample(linearEdge,float2(u.x,u.y/.64));
    here.a*=smoothstep(.035,.27,length((u-p.sun.xy)*float2(2.65,1.)))*(1.-p.sun.z*.7);
    float3 delta=szCloud(photo,sky,u,here,p,phase,wind,night)-photo.sample(linearEdge,u).rgb;
    float rangeY=night ? .014:(dark || am) ? .042:.16;
    float light=clamp(dot(delta,float3(.24,.64,.12))/rangeY,-1.,1.);
    float3 tint=raw/max(.1,max(raw.r,max(raw.g,raw.b)));
    return rgb+tint*(light*cap*mask/255.);
}

float3 shenzhenScene(float2 uv, float3 rgb, float3 raw, texture2d<float> photo,
                     texture2d<float> sky, texture2d<float> fleet, constant Params &p,
                     float phase, float wind, bool night, bool dark) {
    float2 size=float2(1024.,night ? 359.:360.),q=uv*size;
    float x=q.x,y=q.y;
    float time=fract(phase);
    if(y<237.) {
        if((x>765. && x<790. && y>46. && y<227.) || (x>551. && x<564. && y>182. && y<205.))
            rgb=shenzhenGlass(q,rgb,raw,photo,sky,p,time,wind,night,dark);
        return saturate(rgb);
    }
    float3 leaves=szWindTree(q,size,raw,photo,p,time,wind,int(p.city.y));
    return saturate(rgb+(leaves-raw));
}
