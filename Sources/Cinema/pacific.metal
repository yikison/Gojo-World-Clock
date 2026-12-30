// Road surveyed on the four 1915 x 821 Golden Gate plates (dusk normalized
// from 1916 pixels). x grows towards San Francisco and the near approach.
float pacificDeck(float x,bool night,bool dusk) {
    // Follow the crest, then the descending span. The long-exposure
    // plates place the headlight band higher, especially on the approach.
    float rise=max(0.,1390.-x);
    float road=398.+.146*(x-1390.)+.000845*rise*rise;
    float offset=smoothstep(1345.,1465.,x);
    float approach=saturate((x-1450.)/450.);
    if(night) return road-mix(1.9,4.8+8.2*approach,offset);
    if(dusk) return road-mix(1.35,2.9+1.6*approach,offset);
    return road+smoothstep(1490.,1700.,x)*1.25-2.6*smoothstep(1770.,1850.,x);
}

float pacificPost(float x,float lo,float hi,float aa) {
    return smoothstep(lo-aa,lo+aa,x)*(1.-smoothstep(hi-aa,hi+aa,x));
}

float3 pacificVehicle(float3 rgb,float2 pixel,float deck,float along,float phase,int lane,
                      float aa,bool night,bool dusk,bool dawn,bool eco) {
    const float perspective=2.35;
    float dir=lane==0 ? -1.:1.;
    float count=lane==0 ? (night ? 8.:11.):(night ? 9.:12.);
    float travel=2.*dir*phase+(lane==0 ? .19:.63)+(dawn ? .041:dusk ? .084:0.);
    float slot=floor((along-travel)*count+.5);
    float id=slot-count*floor(slot/count);
    float type=hash(float2(id+2.,lane+8.));
    float jitter=(hash(float2(id+12.,lane+1.))-.5)*.34;
    float u=(slot+jitter)/count+travel;
    if(u<0. || u>1.) return rgb;
    float depth=1./(perspective-(perspective-1.)*u);
    float center=1154.+796.*u*depth;
    bool van=type>.84;
    float carLength=mix(2.1,12.8,depth*depth)*(van ? 1.22:mix(.88,1.07,type));
    float dx=(pixel.x-center)/carLength;
    if(abs(dx)>.55+aa/carLength) return rgb;
    float x=dx*dir;
    float up=(deck-pixel.y)/carLength;
    float edge=aa/carLength;
    float life=smoothstep(1178.,1214.,center);
    // The compact shadow touches the tires and is clipped above the near rail.
    float shadow=soft(x,-.53,.51,.14)*soft(up,-.07,.12,.063);
    rgb*=1.-life*(night ? .27:.39)*shadow;
    float roof=soft(x,van ? -.48:-.39,van ? .43:.30,van ? .085:.185);
    float top=.195+(van ? .27:.195)*roof;
    float silhouette=smoothstep(.032-edge,.032+edge,up)
                     *(1.-smoothstep(top-edge,top+edge,up))
                     *smoothstep(-.49-edge,-.49+edge,x)
                     *(1.-smoothstep(.46-edge,.46+edge,x));
    float3 paint=type>.70 ? float3(.91,.88,.79):type>.44 ? float3(.19,.39,.53):
                 type>.21 ? float3(.58,.19,.14):float3(.39,.43,.46);
    float3 lighting=night ? float3(.75,.66,.56):dusk ? float3(.77,.71,.72):
                    dawn ? float3(1.,.86,.72):float3(1.,.98,.95);
    float3 fill=night ? float3(.055,.034,.028):float3(.075,.088,.099);
    float glass=roof*smoothstep(.206-edge,.206+edge,up)
                   *(1.-smoothstep(top-.068-edge,top-.068+edge,up));
    float upper=smoothstep(top-.071-edge,top-.071+edge,up);
    float end=dir>0. ? smoothstep(.31,.46,x):1.-smoothstep(-.49,-.30,x);
    float3 side=mix(paint*.64+fill,paint*1.14+fill,upper);
    float pillar=1.-smoothstep(.016,.046,abs(x+.058));
    glass*=1.-.61*pillar;
    side=mix(side,fill+float3(.049,.072,.106),.87*glass)*(1.-.24*end);
    rgb=mix(rgb,saturate(side*lighting),silhouette*life);
    if(!eco) {
        float wheel=max(1.-smoothstep(.059,.103,length(float2((x+.30)*.94,up-.054))),
                        1.-smoothstep(.059,.103,length(float2((x-.29)*.94,up-.054))));
        rgb=mix(rgb,fill*.64,.74*life*wheel);
    }
    if(night || dusk) {
        // Two lamps in the visible end panel. The farther bulb sits slightly
        // higher and farther along the deck. Both are masked with the body.
        float at=lane==0 ? -.399:.375;
        float lamp=1.-smoothstep(.038,.078+edge*.45,length(float2(x-at,up-.115)));
        if(!eco) {
            lamp=max(lamp,.72*(1.-smoothstep(.030,.064+edge*.4,
                              length(float2(x-at+.066*dir,up-.171)))));
        }
        float3 lens=lane==0 ? float3(1.,.096,.028):float3(1.,.97,.79);
        rgb=mix(rgb,lens,life*silhouette*lamp*(night ? .99:.92));
    }
    return rgb;
}

float3 pacificTraffic(float3 rgb,float2 uv,constant Params &p,float phase) {
    float2 pixel=uv*float2(1915.,821.);
    if(pixel.x<1154. || pixel.x>1915. || pixel.y<377. || pixel.y>484.) return rgb;
    bool night=p.city.y==2.,dusk=p.city.y==1.,dawn=p.city.y==3.;
    float deck=pacificDeck(pixel.x,night,dusk);
    float scale=p.tile.x*p.cinema.y/(1915.*p.crop.z);
    float aa=clamp(.57/scale,.32,1.65);
    if(pixel.y>deck+aa || pixel.y<deck-14.-aa) return rgb;

    // Source silhouettes at road height, including both legs of each tower.
    // The three approach piers have low wings that also cover the lane.
    float x=pixel.x;
    float blocked=0.;
    if(x<1260.) {
        blocked=max(pacificPost(x,1214.,1226.,aa),pacificPost(x,1242.,1253.,aa));
    } else if(x>1405. && x<1502.) {
        blocked=max(pacificPost(x,1409.,1430.,aa),pacificPost(x,1477.,1498.,aa));
    } else if(x>1686.) {
        blocked=max(pacificPost(x,1690.,1719.,aa),pacificPost(x,1800.,1840.,aa));
        blocked=max(blocked,pacificPost(x,1887.,1916.,aa));
    }
    if(blocked>.999) return rgb;

    float progress=(x-1154.)/796.;
    float along=2.35*progress/(1.+1.35*progress);
    float farLane=(night ? .80:1.)*(.65+.0056*(x-1154.));
    bool eco=p.city.w>.5;
    float3 traffic=pacificVehicle(rgb,pixel,deck-farLane,along,phase,0,aa,night,dusk,dawn,eco);
    traffic=pacificVehicle(traffic,pixel,deck,along,phase,1,aa,night,dusk,dawn,eco);
    return mix(rgb,traffic,1.-blocked);
}

// Original Golden Gate plate, top left origin. Positive distance is open water.
// Protect both the displaced lookup and the final wake, not just the keel.
float pacificWater(float2 a) {
    float x=a.x, y=a.y;
    float bank=max(.530+.084*x,.596*soft(x,.590,.699,.017));
    // Left edges of the near tower leg, its flared foot and the quay.
    float coast=.734-.004*smoothstep(.664,.680,y)-.032*soft(y,.700,.741,.005);
    if(y>.74) {
        coast=min(coast,.728-.082*smoothstep(.748,.779,y)+.039*smoothstep(.831,.867,y));
        coast=min(coast,.684-.030*smoothstep(.886,.917,y));
    }
    float d=min(y-bank,(coast-x)*2.33);
    if(x<.592 || y<.755 || y>.935) return d;
    float rock=max(2.33*max(.612-x,x-.640),max(.773+.87*abs(x-.626)-y,y-.819));
    // Surveyed gaps around the isolated boulder, chips and lower reef.
    float4 dx=2.33*(abs(x-float4(.621,.645,.645,.6395))-float4(.0045,.007,.0055,.0065));
    float4 dy=abs(y-float4(.832,.815,.849,.8715))-float4(.0065,.017,.0075,.0095);
    float4 chips=max(dx,dy);
    d=min(min(d,rock),min(min(chips.x,chips.y),min(chips.z,chips.w)));
    float low=max(2.33*max(.629-x,x-.651),max(.883+1.10*abs(x-.641)-y,y-.915));
    float islet=max(2.33*(abs(x-.609)-.007),abs(y-.903)-.007);
    return min(d,min(low,islet));
}

// A crest only forms at the seaward face. Each rock has its own interval,
// breaking angle, wet footprint and settling time. No crest crosses the bay.
float3 pacificBreak(float3 sea,float3 foam,float2 uv,float clock,float wind,int j,float wet) {
    float2 strike=j==0 ? float2(.615,.808):j==1 ? float2(.649,.837):float2(.633,.898);
    float2 v=(uv-strike)*float2(2.33,1.);
    if(v.x<-.135 || v.x>.048 || abs(v.y)>.068) return sea;
    float count=j==0 ? 22.:j==1 ? 17.:23.;
    float beat=fract(clock)*count+.16*sin(tau*(clock*3.+.23*j))+.57*j;
    float t=fract(beat);
    if(t>.93) return sea;
    float k=floor(beat);
    k-=count*floor(k/count);
    float seed=hash(float2(k+1.,7.+j));
    float power=(.75+.35*seed)*(.87+.17*wind)*(j==0 ? 1.:.82);
    float advance=smoothstep(.02,.35,t),drain=smoothstep(.40,.91,t);
    float burst=soft(t,.195,.555,.148);
    float wash=soft(t,.31,.93,.205);
    float reach=(.049+.027*seed)*(1.-advance)+(.034+.039*seed)*drain;
    float2 r=v+float2(reach,(j==1 ? -.32:.19)*reach-.009*drain);
    float n=coastNoise(r*float2(94.,155.)+float2(31.*seed,.69*t+9.*j));
    float gaps=field(r*float2(57.,78.)+float2(9.*j,12.*seed-t),64.);
    float patch=smoothstep(.26,.69,.65*n+.35*gaps);
    float slope=j==0 ? .37:j==1 ? -.52:.16;
    float ridge=r.y-slope*r.x+.019*(n-.5);
    float lip=soft(t,.08,.415,.135)*spot(float2(r.x,ridge),float2(-.013,0.),float2(.038,.011));
    float lift=(j==0 ? .051:.029)*power*burst;
    float2 jet=v+float2(.008+.34*v.y+.024*(n-.5),.49*lift);
    float spray=burst*spot(jet,float2(0.),float2(.018+.19*lift,.011+.55*lift));
    float edge=r.x+.017+.46*abs(r.y)+.035*(gaps-.5);
    float lace=gaussian(edge/.014)*gaussian((r.y-.004)/.023);
    float back=spot(v,float2(-.018,.006),float2(.038,.015));
    float froth=wash*(1.12*lace+.73*back)*(1.-.44*drain);
    // Only the short splash can climb the exposed left edge of the rock.
    float rim=j==0 ? soft(v.x,-.023,.008,.007)*soft(v.y,-.044,.004,.008):0.;
    float coverage=(1.07*lip+1.24*froth)*wet+1.59*spray*max(wet,rim);
    return mix(sea,foam,saturate(power*coverage*(.28+.72*patch)));
}

// The far pier is just below the horizon. Allow for the full mast and
// pitch of the atlas, even when the panorama shows only a sliver of bay.
float3 pacificPass(float3 sea,texture2d<float> fleet,constant Params &p,float2 uv,
                   float phase,float wind,float age,int rig) {
    bool cargo=rig==3, ferry=rig==5;
    float duration=cargo ? 58.:ferry ? 46.:28.;
    if(age>=duration) return sea;
    float u=age/duration;
    float x=cargo ? mix(.065,.857,u):mix(.824,.064,u);
    float2 size=p.tile.xy/p.crop.zw;
    float floorY=p.crop.y+p.crop.w;
    // The nearer western approach recedes towards the bridge span. The
    // ship's apparent length follows its waterline in the photograph. Do not
    // keep a fixed large sprite while it approaches the far channel.
    float along=saturate((x-.065)/.792);
    float nearY=cargo ? .729:ferry ? .772:.702;
    float farY=cargo ? .665:ferry ? .699:.650;
    float desired=mix(nearY,farY,along);
    float bottom=min(.792,floorY-.008);
    float keel=min(desired,bottom-.025);
    float aspect=cargo ? .35:ferry ? .424:.44;
    float perspective=mix(.72,1.02,smoothstep(.642,.772,keel));
    float lengthPt=min(cargo ? 53.:ferry ? 44.:29.,size.x*(cargo ? .111:ferry ? .093:.063))*perspective;
    // Keep the mast below the surveyed distant embankment and leave a
    // real waterline below the hull even on the shortest panoramic card.
    lengthPt=min(lengthPt,max(0.,keel-.602)*size.y/(aspect+.035));
    lengthPt=min(lengthPt,max(0.,bottom-keel)*size.y/.16);
    if(lengthPt<9.) return sea;
    float life=soft(u,0.,1.,cargo ? .125:.085)*smoothstep(9.,15.,lengthPt);
    float incline=(nearY-farY)/.792;
    if(desired>bottom-.025)incline=0.;
    float direction=cargo ? 1.:-1.;
    if(life<.001 || fleet.get_width()!=768) return sea;
    // pacificWater occludes the hull and its wake behind the tower and quay.
    float2 q=(uv-float2(x,keel))*size/lengthPt;
    q.x*=direction;
    if(q.x>.61 || q.x< -1.98 || q.y<-.45 || q.y>.38) return sea;

    // Keep the atlas projection, pitch, heave and sampling of the 3.6.1 fleet.
    bool fast=rig==4,night=p.city.y==2.,dusk=p.city.y==1.,dawn=p.city.y==3.;
    float shaft=tau*(phase*(cargo ? 15.:fast ? 48.:34.)+.17*rig);
    float roll=(.35+.65*wind)*(cargo ? .42:fast ? 1.18:1.);
    float heave=(.014*sin(shaft)+.006*sin(tau*phase*17.+rig))*roll;
    float pitch=.030*roll*sin(shaft+1.64)+(fast ? .046:0.);
    float tangent=clamp(-incline*direction*size.y/size.x,-.29,.29);
    float yaw=atan(tangent*1.7);
    float2 model=float2(q.x/max(.82,cos(yaw)),q.y-heave+q.x*(pitch-.19*tangent));
    model.x+=sin(yaw)*(cargo ? .074:.125)*(1.-saturate(4.*model.x*model.x));
    float lod=clamp(log2((hullFrames[rig].z-hullFrames[rig].x)*.46/(lengthPt*p.cinema.y)),0.,3.7);

    float ripple=field(float2(14.*q.x+phase*48.,36.*q.y+sin(shaft)),24.)-.5;
    float waterline=model.y-.009*roll*(ripple+sin(shaft+q.x*11.));
    float dist=smoothstep(.642,.772,keel);
    float3 tint=night ? float3(.44,.49,.57):dusk ? float3(.72,.655,.65):
                dawn ? float3(.97,.85,.76):float3(.96,.99,1.);
    float3 ambient=night ? float3(.17,.203,.26):dusk ? float3(.19,.21,.28):
                   dawn ? float3(.50,.46,.43):float3(.33,.44,.50);
    float3 bounce=mix(ambient,sea,night ? .21:.32);
    float3 result=sea;
    // One short, broken propeller disturbance and a narrow bow wash.
    float trail=-q.x-.36;
    float axis=q.y-tangent*q.x-heave-.016+.027*ripple;
    float churn=soft(trail,0.,fast ? 1.53:cargo ? .93:1.26,.16)*
                gaussian(axis/(.029+.064*max(0.,trail)))*exp(-1.65*max(0.,trail));
    float bow=spot(float2(q.x,waterline),float2(.374,.002),float2(.105,.021));
    float3 wash=mix(sea,tint,night ? .34:dusk ? .45:.68);
    result=mix(result,wash,(churn+.78*bow)*(.65+.55*ripple)*(cargo ? .63:fast ? .96:.82)*(.6+.4*dist));
    if(abs(q.x)<.54) {
        float span=soft(model.x,-.50,.50,.095);
        float contact=gaussian((waterline-.009)/.025)*span;
        result*=1.-.215*contact;
        if(waterline>0. && waterline<.18) {
            float2 reflected=float2(model.x+.11*ripple,-1.72*waterline+.046*ripple);
            float4 m=hullMaterial(fleet,reflected,rig,lod+.45);
            result+=(m.rgb*tint-result*m.a)*(.28+.18*ripple)*exp(-15.*waterline)*span;
        }
        if(model.y<.035) {
            float4 m=hullMaterial(fleet,model,rig,lod);
            float side=.88+.12*smoothstep(-.23,.39,dusk ? -model.x:model.x);
            float3 paint=m.rgb*tint*side;
            // Premultiplied ambient fill from the local water, strongest at
            // the dark keel. Keep white tops subdued in the far channel.
            float heel=smoothstep(-.18,0.,model.y);
            float fill=(night ? .30:dusk ? .195:dawn ? .18:.115)+.13*(1.-dist);
            paint=mix(paint,bounce*m.a,fill*(.71+.29*heel));
            float edge=1.-smoothstep(-.026,.014,waterline);
            result+=(paint-result*m.a)*edge;
        }
    }
    return mix(sea,result,life);
}

float3 pacificScene(float2 uv,float3 rgb,float3 raw,texture2d<float> photo,texture2d<float> sky,
                     texture2d<float> fleet,constant Params &p,float phase,float wind,bool night,bool dark) {
    phase=fract(phase);
    float x=uv.x,y=uv.y;
    bool dawn=p.city.y==3.,eco=p.city.w>.5;
    if(x>.734) return saturate(rgb);
    if(y<.53) {
        // Two strands of low fog move east along the Marin ridges, clear of the cables.
        if(x>.26 && x<.606 && y>.395 && y<.506) {
            float f=phase+(dawn ? .09:night ? .81:dark ? .63:.41);
            float h=field(float2(9.*x-4.*f,52.*y),4.);
            float veil=gaussian((y-.425-.013*sin(21.*x)-.018*(h-.5))/.015);
            float fog=veil*soft(x,.26,.602,.068)*smoothstep(.18,.79,h);
            if(!eco) fog+=.56*soft(x,.397,.606,.046)*gaussian((y-.476-.010*sin(33.*x))/.011)*
                           field(float2(18.*x-8.*f,68.*y),4.);
            float3 haze=dawn ? float3(.99,.84,.68):dark ? float3(.62,.66,.76):float3(.86,.92,.98);
            rgb=mix(rgb,haze,fog*(dawn ? .135:night ? .025:dark ? .06:.065));
        }
        // A small staggered lead and two followers, never in the tower span.
        if(!eco && !dark && x>.31 && x<.61 && y>.108 && y<.34) {
            float b=fract(phase*(dawn ? 1.:2.)+(dawn ? .67:.12))/.29;
            if(b<1.) for(int i=0;i<3;i++) {
                float2 q=uv-mix(float2(.33,.286),float2(.613,.148),b)+float2(.018*i,.013*sin(9.*b+2.*i));
                q.x*=2.33;
                float wing=abs(q.y+abs(q.x)*(.45+.49*sin(tau*(phase*(102.+i*7.)+.28*i))));
                float a=soft(b,0.,1.,.15)*soft(x,.31,.61,.025)*soft(q.x,-.012,.012,.005)*gaussian(wing/.0039);
                rgb=mix(rgb,float3(.095,.125,.15),.82*a*smoothstep(.028,.075,length((uv-p.sun.xy)*float2(2.33,1.))));
            }
        }
        return saturate(rgb);
    }
    float d=pacificWater(uv);
    bool sprayZone=x>.601 && x<.620 && y>.76 && y<.82;
    if(d<=0. && !sprayZone) return saturate(raw);
    float wet=smoothstep(.0005,.005,d);
    // Distance along the swell is compressed towards the far shore.
    // Swell travels towards the rocks. The separate wave periods close
    // at 120 s. The shorter, crossed chop breaks up each advancing face.
    float depth=smoothstep(.548,.925,y);
    float z=log(1.+5.*(y-.53));
    float group=field(float2(12.*x-24.*phase,5.*z-1.8*x),24.)-.5;
    float across=17.*x-2.5*z;
    float travel=10.7*z+6.8*x-88.*phase+.82*group;
    float roll=field(float2(travel,across+.47*group),88.)-.5;
    float chop=eco ? 0.:field(float2(21.*z-5.*x-125.*phase+1.4*roll,
                                      39.*x+4.*z+.72*group),125.)-.5;
    float slope=sin(tau*(travel*.5+.35*roll+.18*chop));
    float face=.53*slope+.97*roll+.70*chop;
    float facets=eco ? roll:field(float2(75.*z+14.*x-192.*phase+1.42*face,
                                         73.*x-7.*z+.53*roll),192.)-.5;
    float strength=(.70+.30*wind)*(.84+.35*group)*(eco ? .84:1.);
    float motion=strength*(.38+.62*depth)*smoothstep(.002,.023,d);
    float2 shift=float2(.0064*face+.005*chop+.003*facets,.012*face+.007*chop+.004*facets);
    float2 tap=uv+shift*motion*smoothstep(0.,.018,1.-y);
    float clearance=pacificWater(tap);
    float valid=smoothstep(.001,.009,clearance);
    float3 sea=mix(raw,photo.sample(linearEdge,tap).rgb,.87*wet*valid);

    // The exposed facets reflect this plate's cool open sky. Warm tower
    // reflections stay in their photographed footprint and fold with the chop.
    float3 skyLight=photo.sample(linearEdge,float2(.12+.44*x,.235+.11*depth)).rgb;
    float crest=smoothstep(.07,.97,face+.94*facets)*(.66+.62*chop+.38*roll);
    // Use the local blue gradient to keep fine ripples on an exposed face.
    float ripple=(sea.b-photo.sample(linearEdge,tap+float2(0.,.004)).b)
                 *smoothstep(.005,.012,clearance);
    float glimmer=(.85+.98*facets)*clamp(1.+ripple*(night ? 41.:11.),.12,1.96);
    float shade=smoothstep(.04,.88,-face);
    float3 glint=night ? skyLight*(1.93-3.*min(.34,skyLight.g)):dark ? skyLight*.87:skyLight;
    float light=night ? .92:dark ? .34:.16;
    sea*=1.-motion*(.23*shade+.05*chop);
    sea+=max(glint-sea,0.)*saturate(light*motion*crest*glimmer);
    if(x>.55 && x<.675 && y>.739 && y<.968) {
        float3 foam=dawn ? float3(.86,.812,.736):night ? float3(.47,.54,.63):
                    dark ? float3(.43,.472,.54):float3(.89,.925,.934);
        foam=mix(foam,sea,night ? .20:.16);
        float clock=phase-(dawn ? .4:night ? 1.8:dark ? 4.2:2.8)/120.;
        sea=pacificBreak(sea,foam,uv,clock,wind,0,wet);
        if(!eco) {
            sea=pacificBreak(sea,foam,uv,clock,wind,1,wet);
            sea=pacificBreak(sea,foam,uv,clock,wind,2,wet);
        }
    }
    if(!eco && wet>0. && y>.596 && y<.89) {
        float t=phase+(dawn ? .018:night ? -.012:dark ? .009:0.);
        float3 ship=pacificPass(sea,fleet,p,uv,phase,wind,120.*fract(t+27./120.),3);
        ship=pacificPass(ship,fleet,p,uv,phase,wind,120.*fract(t-36./120.),5);
        ship=pacificPass(ship,fleet,p,uv,phase,wind,120.*fract(t-84./120.),4);
        sea=mix(sea,ship,wet);
    }
    return saturate(sea);
}
