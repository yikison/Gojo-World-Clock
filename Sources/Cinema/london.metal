// Stained glass and the engraved chapter ring are progressively resolved
// when a card is enlarged. Coordinates are local to the face, not the tile.
float3 londonChapter(float3 glass,float2 q,float r,float px) {
    float3 iron=float3(.092,.160,.228),gold=float3(.855,.658,.318);
    float a=atan2(q.x,-q.y);
    float u=a*12./tau;
    float h=round(u);
    float sector=(u-h)*tau/12.;
    float2 local=float2(r*sin(sector),r*cos(sector));
    float edge=.60/px;
    float ring=1.-smoothstep(.008,.008+edge,min(abs(r-.554),abs(r-.823)));
    float spoke=1.-smoothstep(.002,.002+edge,abs(sin(a*6.))*r/6.);
    float rail=1.-smoothstep(.006,.006+edge,abs(r-.881));
    float tick=1.-smoothstep(.005,.005+edge,abs(sin(a*30.))*r/30.);
    float3 enamel=glass*(1.-.115*spoke*(1.-smoothstep(.46,.545,r)));
    enamel=mix(enamel,iron,.62*ring);
    enamel=mix(enamel,gold,rail);
    enamel=mix(enamel,iron,.83*tick*soft(r,.829,.941,.024));
    // XII I II III IV V VI VII VIII IX X XI. Read the tallest stroke
    // first so the same face stays legible when the clock is turned.
    if(abs(local.y-.692)<.117 && abs(local.x)<.144 && px>20.) {
        int hour=int(h+12.)%12;
        int n=hour==0 || hour==3 || hour==7 ? 3:hour==8 ? 4:
              hour==1 || hour==5 || hour==10 ? 1:2;
        float width=n==4 ? .066:.079;
        float ink=0.;
        for(int i=0;i<n;i++) {
            float x=local.x-(float(i)-float(n-1)*.5)*width;
            float y=(local.y-.692)/.093;
            bool v=(hour==4 && i==1)||(hour>=5 && hour<=8 && i==0);
            bool cross=(hour==9 && i==1)||((hour==0 || hour>=10) && i==0);
            float gap=v ? abs(abs(x)-.016*(1.+y)) : cross ? abs(abs(x)-.033*abs(y)) : abs(x);
            ink=max(ink,1.-smoothstep(.009,.009+edge,gap));
        }
        enamel=mix(enamel,iron,ink*soft(local.y,.585,.798,.025));
    }
    return mix(glass,enamel,smoothstep(8.,18.,px));
}

// Source UV is top-down. Invert the measured dial axes before measuring hand distances.
float3 londonDial(float2 uv, float3 raw, float minutes, int part, float radiusPt) {
    float cy = part==3 ? 260. : part==0 ? 261. : part==1 ? 259.5 : 258.5;
    float2 q = uv*float2(2048.,768.)-float2(part==2 ? 1770.5 : 1770.,cy);
    q.x /= 17.5;
    q.y = (q.y+q.x*(part==0 ? 1.5 : 1.))/(part==3 ? 17.5 : 17.);
    float r = length(q);
    if (r>=.965) return raw;

    // The old crossed hands reach about .56R. Keep the photographed enamel and gilded rim.
    float3 glass = part==3 ? float3(.957,.953,.945) : part==0 ? float3(.937,.937,.929)
                 : part==1 ? float3(.976,.898,.659) : float3(.984,.969,.918);
    glass *= 1.019-.056*r*r-.018*q.y+.012*q.x;
    float magnified=smoothstep(8.,20.,radiusPt);
    glass=londonChapter(glass,q,r,radiusPt);
    float3 face=mix(glass,raw,smoothstep(.56+.34*magnified,.685+.272*magnified,r));
    float m = minutes*(tau/60.), h = minutes*(tau/720.);
    float2 vm = float2(sin(m),-cos(m)), vh = float2(sin(h),-cos(h));
    float unit = 1./max(radiusPt,1.);
    float aa = .34*unit;
    float dm = lineDist(q,-vm*(.18*magnified),vm*.835)-max(.060-.038*magnified,.29*unit);
    float dh = lineDist(q,-vh*(.135*magnified),vh*.55)-max(.089-.055*magnified,.39*unit);
    if(magnified>.01) {
        float leaf=abs(dot(q,float2(vh.y,-vh.x)))+.31*abs(dot(q,vh)-.396)-.073;
        dh=min(dh,leaf);
        dm=min(dm,length(q-.616*vm)-.043);
    }
    float pin = r-max(.112,.44*unit);
    float ink = (1.-smoothstep(-aa,aa,min(pin,min(dm,dh))))*(1.-smoothstep(.89,.965,r));
    float3 hands=mix(face,float3(.040,.077,.121),ink);
    return mix(hands,float3(.96,.76,.36),magnified*(1.-smoothstep(.036,.070,r)));
}

// Piecewise river boundary, including the steps at the foot of Westminster Bridge.
float londonBank(float x) {
    float y = .692+.004*saturate(x/.26)+.011*saturate((x-.26)/.14);
    y += .019*saturate((x-.4)/.32)+.006*saturate((x-.72)/.174);
    if (x<.894) return y;
    return y+.013*smoothstep(.894,.897,x)+.019*smoothstep(.906,.909,x)
            +.031*smoothstep(.923,.926,x)+.081*smoothstep(.959,.962,x)+.008*saturate((x-.962)/.038);
}

float3 londonRiver(float2 uv, float3 raw, texture2d<float> photo, float phase, float wind,
                   float heightPt, float coverage, float split, int part, bool eco) {
    float depth = saturate((uv.y-.69-.039*uv.x)/.29);
    float z = log(1.+2.*depth)*.910239;
    float noise = field(float2(uv.x*32.+phase*32.,z*16.),32.)-.5;
    float a = sin(tau*(19.*uv.x-7.*z+17.*phase)+4.8*noise);
    float slope = a;
    if (!eco) {
        float chop = field(float2(uv.x*53.-phase*53.,z*29.),53.)-.5;
        float b = sin(tau*(-33.*uv.x-11.*z+29.*phase)+6.7*chop);
        float detail = smoothstep(1.6,3.5,.29*heightPt*(1.+2.*depth)/20.);
        slope += .36*detail*(b-a);
    }
    float force = part==0 ? 1. : part==3 ? .73 : part==1 ? .86 : .68;
    force *= (.70+.30*wind)*(.38+.62*depth);
    float2 offset = float2(.0028*(slope+split),.006*(.83*slope+.34*noise))*force;
    float2 tap = uv+offset;
    if (tap.y<londonBank(tap.x) || (abs(tap.x-.866)<.002 && tap.y<.788)) tap=uv;
    float3 bent = photo.sample(linearEdge,tap).rgb;
    float3 water = mix(raw,bent,eco ? .43 : .72);
    float bright = max(bent.r,bent.b);
    float glint = part==0 ? .20 : part==3 ? .14 : part==1 ? .15 : .11;
    float beam = soft(uv.x,.433,.729,.025)+soft(uv.x,.805,.94,.035);
    float crest = smoothstep(.38,.98,slope+.28*noise)*smoothstep(.21,.80,bright);
    water *= 1.+force*(.106*slope+(eco ? 0. : glint*crest*(.36+.64*beam)));
    return mix(raw,water,coverage);
}

float3 londonScene(float2 uv, float3 rgb, float3 raw, texture2d<float> photo, texture2d<float> sky,
                   texture2d<float> fleet, constant Params &p, float phase, float wind, bool night, bool dark) {
    if (any(uv<0.) || any(uv>1.)) return saturate(raw);
    int part = int(p.city.y);
    bool eco = p.city.w>0.;
    float2 meter = p.tile.xy/p.crop.zw;
    phase = fract(phase);
    float t = phase*tau;
    if (abs(uv.x-.8644)<.010 && abs(uv.y-.338)<.026)
        return saturate(londonDial(uv,raw,p.city.z,part,meter.x*(17.5/2048.)));
    if (uv.y<.676) {
        // Fixed flagpole, free trailing edge. Keep birds out of the flag and solar disc.
        if (!eco && uv.x>.524 && uv.x<.536 && uv.y>.232 && uv.y<.275) {
            float f = saturate((uv.x-.525)/.008);
            float sway = sin((part==3 ? 13. : 19.)*t-5.*f);
            float2 delta = float2(0.,.005*f*sway*(.5+.5*wind));
            float cloth = soft(uv.x,.524,.536,.002)*soft(uv.y,.232,.275,.008);
            rgb = mix(rgb,photo.sample(linearEdge,uv+delta).rgb,cloth);
        }
        if (!eco && !dark && uv.y<.217 && uv.x>.38 && uv.x<.75) {
            float f = fract(part==3 ? phase+.78 : 2.*phase+.02)/.29;
            float2 v = (uv-mix(float2(.687,.163),float2(.408,.121),f))*float2(2.667,1.);
            if (f<1. && abs(v.x)<.13) {
                float vis = soft(f,0.,1.,.11)*smoothstep(.047,.10,length((uv-p.sun.xy)*float2(2.667,1.)));
                for (int j=0;j<3;j++) {
                    float2 b = v-float2(.043*j,.010*j+.009*sin(3.*tau*f+j));
                    b.y += .026*sin(3.14159*f);
                    float d = abs(b.y+abs(b.x)*(.45+.52*cos(t*(213.+j*7.)+j)));
                    float wing = (1.-smoothstep(.001,.005,d))*(1.-smoothstep(.007,.012,abs(b.x)));
                    rgb = mix(rgb,float3(.086,.12,.16),.80*vis*wing);
                }
            }
        }
        if (night && !eco && uv.y>.58 && uv.x>.44 && uv.x<.80) {
            float light = smoothstep(.50,.93,raw.r)*soft(uv.y,.58,.676,.024)*soft(uv.x,.44,.80,.023);
            rgb *= 1.+.083*light*sin(t*5.+floor(uv.x*110.)*1.7);
        }
        return saturate(rgb);
    }

    float coverage = smoothstep(0.,.014,uv.y-londonBank(uv.x));
    coverage *= 1.-soft(uv.x,.8636,.8684,.001)*(1.-smoothstep(.784,.791,uv.y));
    if (p.crop.x<0.) coverage *= smoothstep(0.,.10,uv.x);
    if (eco && coverage<=0.) return raw;
    if (eco) return saturate(londonRiver(uv,raw,photo,phase,wind,meter.y,coverage,0.,part,true));

    // When aspect-fill hides the near reach, take the receding channel past the far embankment.
    float farLane = 1.-smoothstep(.731,.89,p.crop.y+p.crop.w);
    float entry = part==3 ? 90. : part==0 ? 76. : part==1 ? 62. : 100.;
    float age = fract(phase+(8.-entry)/120.)*120.-8.;
    float dir = (night || part==3) ? -1. : 1.;
    float x = (dir>0. ? age/96. : 1.-age/96.)*(1.-.18*farLane);
    float u = saturate(x);
    float nearY = .771+u*(.051+u*(.123-.097*u));
    float bend = saturate((u-.60)/.27);
    float farY = .705+u*(.021+.019*u)+.052*bend*bend*(3.-2.*bend);
    float2 keel = float2(x,mix(nearY,farY,farLane));
    float dy = mix(.051+u*(.246-.291*u),.021+.038*u+1.15556*bend*(1.-bend),farLane);
    float hull = min(.363*meter.y,23.+.16*meter.y)*(.90+.12*smoothstep(0.,1.,u));
    hull *= (night ? .96 : part==3 ? .98 : 1.)*(1.-.42*farLane);
    float2 q = (uv-keel)*meter/max(1.,hull);
    q.x *= dir;
    float life = soft(age,-8.,112.,8.);
    // The last pier is closer than the boat. Fade the wake only on open water.
    float edge = .975-.012*smoothstep(.763,.792,uv.y)-.002*smoothstep(.792,.858,uv.y);
    float pier = smoothstep(edge-.001,edge+.001,uv.x)*(1.-smoothstep(.858,.878,uv.y));
    float body = soft(q.x,-.57,.57,.056)*(1.-smoothstep(-.015,.014,q.y));
    life *= (1.-pier)*max(body,coverage);
    if (p.crop.x<0.) life *= smoothstep(0.,.10,uv.x);
    float split = 0.;
    if (uv.x>.806 && uv.x<.935 && q.x<-.48 && q.x>-1.85) {
        float side = q.y-q.x*dir*dy*meter.y/meter.x;
        split = sign(side)*gaussian((abs(side)+.09*q.x)/.045)*soft(-q.x,.48,1.85,.36)
              *soft(uv.x,.806,.935,.024)*life;
    }
    float3 water = coverage>0. ? londonRiver(uv,raw,photo,phase,wind,meter.y,coverage,split,part,false) : raw;
    return saturate(fleetPass(water,fleet,p,uv,keel,dir*float2(1.,dy),hull,1,life,phase,wind,night ? .78 : 1.02));
}
