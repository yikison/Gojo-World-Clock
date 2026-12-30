// All survey coordinates refer to the original Auckland photographs, y down.
// Upper envelope of the island, marina, moored hulls and right-hand wharf piles.
float aucklandShore(float x) {
    float4 r=saturate((x-float4(.340,.518,.640,.785))/float4(.025,.060,.160,.215));
    return .650+dot(r,float4(.008,.012,.002,.021));
}

float3 aucklandLights(float3 rgb,float3 raw,texture2d<float> photo,float2 a,
                       float2 scale,constant Params &p,float phase,bool night) {
    float2 tip=float2(.784,night ? .132:.133);
    float2 delta=(a-tip)*scale;
    if(all(abs(delta)<4.) && all(tip>=p.crop.xy) && all(tip<=p.crop.xy+p.crop.zw)) {
        float flash=max(0.,cos(tau*(34.*phase+.63)));
        float core=exp(-dot(delta,delta)*1.35);
        float glow=exp(-dot(delta,delta)*.24);
        rgb+=float3(1.,.084,.032)*(core*.43+glow*.112)*flash*flash*flash*flash;
    }
    if(a.y<.385 || a.y>.598 || a.x<.483 || a.x>.945) return rgb;
    if(abs(a.x-.784)<.018 && a.y<.50) return rgb;
    // Existing compact lit windows only. Avoid the open sky at sunset.
    float3 weights=float3(.24,.64,.12);
    float lum=dot(raw,weights);
    if(lum<.24) return rgb;
    float h=hash(floor(a*float2(258.,94.)));
    if(h<.39) return rgb;
    float2 d=1.85/float2(photo.get_width(),photo.get_height());
    float3 rim=photo.sample(linearEdge,a+float2(0.,d.y)).rgb+
               photo.sample(linearEdge,a-float2(0.,d.y)).rgb;
    float peak=smoothstep(.065,.24,lum-.5*dot(rim,weights))*smoothstep(.24,.59,lum);
    float on=soft(fract(phase*(2.+floor(h*4.))+h*17.),.0,.64,.105);
    return rgb*(1.+peak*(on-.57)*(night ? .53:.39));
}

// Two independent water scales advect across the photograph. Only the
// sampling positions move. No light source is synthesized on open water.
float2 aucklandWaves(float2 a, float depth, float phase, float wind) {
    float distance = log(1. + 6. * max(0., depth));
    float swell = field(float2(31.*a.x + 37.*phase, 46.*distance + 5.*a.x), 37.) - .5;
    float chop = field(float2(79.*a.x + 166.*phase, 107.*distance + 1.6*swell), 83.) - .5;
    float strength = (.32 + .68*wind) * (.47 + .53*smoothstep(.01,.23,depth));
    return float2(swell + .52*chop, chop - .61*swell)*strength;
}

float3 aucklandWater(texture2d<float> photo, float2 a, float2 inset, float span) {
    a.y = max(a.y, aucklandShore(a.x) + .009);
    return photo.sample(linearEdge,(a-inset)/span).rgb;
}

// Relight the shared premultiplied material in the direction of the plate.
// Paint, the obscured waterline and its reflection use the same coordinates.
float4 aucklandHull(texture2d<float> fleet, float2 model, int rig, float lod,
                    float part, float heel, float direction) {
    bool sail = rig == 2;
    float height = saturate(-model.y);
    if (sail) model.x -= height*heel;
    float4 mat = hullMaterial(fleet,model,rig,lod);
    float side = saturate(.5 + direction*model.x);
    float3 light = float3(.95,.98,1.) * (.92 + .08*(1.-side));
    if (part == 3.) light = mix(float3(1.,.88,.71),float3(.69,.71,.75),side);
    if (part == 1.) light = mix(float3(.50,.52,.60),float3(.98,.72,.50),side);
    if (part == 2.) light = float3(.34,.41,.50);
    if (sail) {
        float chord = clamp(model.x/max(.15,1.-height),-.48,.48);
        light *= .93 + .10*smoothstep(.0,.24,abs(chord));
    }
    // A darker strip at the wetted side, lit gunwale above it.
    float wetSide = 1.-smoothstep(.025,.093,-model.y);
    mat.rgb *= light*(1.-.40*wetSide);
    if (part == 2. && !sail) {
        float cabin = soft(model.x,-.36,.31,.06)*gaussian((model.y+.115)/.028);
        float pane = soft(fract(11.*(model.x+.45)),.05,.90,.19);
        mat.rgb += float3(.94,.64,.32)*mat.a*cabin*(.32+.48*pane);
    }
    return mat;
}

float3 aucklandVessel(float3 water, texture2d<float> photo, texture2d<float> fleet,
                      float2 a, float2 inset, float span, float2 wave, float offshore,
                      float2 q, float heading, float course, float lengthPt, float density,
                      float range, float phase, float wind, float part, bool passenger) {
    int rig = passenger ? 5:2;
    float lod = clamp(log2(hullFrames[rig].z-hullFrames[rig].x)-log2(2.2*lengthPt*density),0.,3.7);
    float roll = field(float2(phase*29.,3.7+heading),29.)-.5;
    float pitch = field(float2(phase*43.,7.5+heading),43.)-.5;
    float load = (.38+.62*wind)*(passenger ? .58:1.);
    float heel = heading*(.046 + .115*wind + roll*.083);
    float waterline = q.y - .055*load*roll - q.x*(.65*course + .074*load*pitch);
    waterline += .023*wave.y;
    float immersion = passenger ? .031:.037;
    float2 model = float2(q.x, waterline-immersion);
    float3 rgb = water;

    // Wake width is foreshortened offshore. The centre follows the course
    // aft of the transom, with wind disrupting both arms in the same water.
    if (q.x<-.31 && offshore>0.) {
        float run = -q.x-.31;
        float extent = (.91+.47*range+.48*wind)*(passenger ? 1.26:1.);
        float across = abs(q.y-q.x*course + .064*wave.y*(1.+run));
        float foam = saturate(.67+1.45*wave.x-.58*wave.y);
        float opening = .039+run*(.039+.049*range+.024*wind);
        float crest = gaussian((across-opening)/(.023+.018*run));
        float churn = gaussian(across/(.04+.05*run));
        float wake = soft(run,0.,extent,.16)*offshore*(1.-smoothstep(.20,extent,run));
        float2 shift = float2(.004*heading, .013*(.88+.62*wave.x));
        float3 lifted = aucklandWater(photo,a+shift,inset,span);
        float3 dipped = aucklandWater(photo,a-shift,inset,span);
        // Select the brighter facet from the same patch of water, including
        // its original hue. There is no independent white wake at night.
        float3 luma = float3(.24,.64,.12);
        float3 facet = dot(lifted-dipped,luma)>0. ? lifted:dipped;
        float fall = gaussian((across-opening-.041)/(.028+.020*run));
        rgb *= 1.-wake*(.24*fall+.14*churn);
        float white = wake*foam*(.78*crest+.30*churn);
        rgb = mix(rgb,facet,saturate(wake*(.92*crest+.36*churn)));
        if (part!=2.) rgb += white*(part==1. ? .08:.18)*(1.-rgb);
        else rgb += white*.19*facet;
    }
    if (abs(q.x)>.61) return rgb;

    // From the very first submerged pixel the same cut through the hull
    // appears upside down. The water breaks up the image with distance.
    float aa = clamp(.64/(lengthPt*density),.006,.048);
    if (waterline>=-aa && offshore>0.) {
        float below = max(0.,waterline);
        float shear = field(float2(phase*83.+q.x*2.3,below*32.+heading),83.)-.5;
        float2 reflected = float2(q.x + (wave.x+.73*shear)*below*.87,
                                  -immersion-below*(1.85+.42*wave.y));
        float4 image = aucklandHull(fleet,reflected,rig,lod+.32,part,heel,heading);
        float amount = offshore*exp(-4.25*below)*(.62+.43*shear+.24*wave.y);
        rgb += amount*(image.rgb-image.a*rgb);
    }
    float contact = soft(q.x,-.51,.48,.12)*gaussian((waterline-.010)/(.028+aa));
    rgb *= 1.-.65*contact*offshore;
    // A small lip of displaced water climbs the bow then falls astern.
    if (q.x>.21 && abs(waterline)<.10 && offshore>0.) {
        float arc = gaussian((q.x-.404)/.112)*gaussian((waterline+.013-.016*wave.x)/(.016+aa));
        float3 bow = aucklandWater(photo,a+float2(.002*heading,.009),inset,span);
        rgb = mix(rgb,bow,arc*offshore*(.44+.24*wind));
    }
    if (waterline<aa) {
        float4 hull = aucklandHull(fleet,model,rig,lod,part,heel,heading);
        if (part==1. || part==2.) {
            float2 lamp = passenger ? float2(.36,-.125):float2(.39,-.158);
            float3 colour = heading>0. ? float3(.08,.73,.47):float3(.91,.12,.042);
            float radius = max(.020,.52/lengthPt);
            hull.rgb += colour*spot(model,lamp,float2(radius))*.83;
        }
        float visible = 1.-smoothstep(-aa,aa,waterline);
        rgb += visible*(hull.rgb-hull.a*rgb);
    }
    return rgb;
}

float3 aucklandScene(float2 uv, float3 rgb, float3 raw, texture2d<float> photo,
                     texture2d<float> sky, texture2d<float> fleet, constant Params &p,
                     float phase, float wind, bool night, bool dark) {
    bool dawn = p.city.y==3.;
    float2 inset = dawn ? float2(.096,.048):float2(0.);
    float span = dawn ? .904:1.;
    float2 a = uv*span+inset;
    float2 scale = p.tile.xy/(span*p.crop.zw);
    phase = fract(phase);
    if (dark && a.y<.60) rgb=aucklandLights(rgb,raw,photo,a,scale,p,phase,night);
    if (a.y<.64) return saturate(rgb);

    // In eco mode the outer pass can already contain generic water glitter.
    // Rebase the waterfront on the plate before applying a single refraction.
    if (a.y>.64) rgb=raw;
    float depth = a.y-aucklandShore(a.x);
    float offshore = smoothstep(.009,.040,depth);
    float2 wave = float2(0.);
    if (offshore>0.) {
        wave = aucklandWaves(a,depth,phase,wind);
        float2 shift = wave*float2(.0047,.011);
        float gain = p.city.w>.5 ? .44:(night ? .69:.82);
        if (dawn) gain *= .50+.50*smoothstep(.012,.055,abs(a.x-.125));
        float3 face = aucklandWater(photo,a+shift,inset,span);
        if (p.city.w<=.5) {
            // A short facet catches a neighbouring reflection. Keep dark
            // channels dark, and let the photographed colour drive the glint.
            float crest = smoothstep(.055,.41,abs(wave.y-.33*wave.x));
            float3 lee = aucklandWater(photo,a-shift*.76,inset,span);
            float3 edge = max(face-lee,0.);
            face += crest*(.48*edge + face*(night ? .12:.19));
            face -= (1.-crest)*.12*max(lee-face,0.);
        }
        rgb=mix(raw,face,offshore*gain);
    }
    if (p.city.w>.5 || offshore<=0. || fleet.get_width()!=768) return saturate(rgb);

    float bottom = inset.y+span*(p.crop.y+p.crop.w);
    float origin = dawn ? .55:(night ? .54:(dark ? .49:.52));
    float width = min(1.,span*p.crop.z);
    float track = min(1.,width+.28);
    float left = clamp(inset.x+span*p.crop.x-.79*(track-width),0.,1.-track);
    for (int j=0;j<2;j++) {
        bool distant = j==0;
        bool passenger = night && !distant;
        float heading = distant ? -1.:1.;
        float u = fract(phase+origin+(distant ? -.075:0.));
        float x = left+track*(distant ? 1.07-1.32*u:1.36*u-.08);
        // Project two shallow bends onto the water plane. The tangent
        // below is dy/dx, so a left-moving wake follows the same bend.
        float bend = distant ? .026:-.022;
        float grade = (distant ? .034:.049)+bend*(1.-2.*x);
        float y = (distant ? .744:.792)+(distant ? .034:.049)*x+bend*x*(1.-x);
        float range = saturate((y-.712)/.134);
        float lengthPt = scale.y*(distant ? .060+.008*x:.117+.014*x)*(passenger ? 1.37:1.);
        lengthPt = min(lengthPt,.16*p.tile.x);
        // The shore envelope increases to the right. Protect the entire
        // mast, including heel and pitch, even at the end of the wharf.
        float limit = aucklandShore(x+.62*lengthPt/scale.x)+.009;
        float headroom = (y-limit)*scale.y;
        lengthPt = min(lengthPt,max(1.,headroom/(passenger ? .45:1.10)));
        float2 q = (a-float2(x,y))*scale/lengthPt;
        q.x *= heading;
        if (q.x< -2.8 || q.x>.62 || q.y< (passenger ? -.44:-1.10) || q.y>.60) continue;
        float clearPt = min((y-limit)*scale.y-.20*lengthPt,(bottom-y)*scale.y-.14*lengthPt);
        float life = soft(u,0.,1.,.034)*smoothstep(.0,2.,clearPt)*smoothstep(4.,8.5,lengthPt);
        if (life<.001) continue;
        float course = heading*grade*scale.y/scale.x;
        float3 boat = aucklandVessel(rgb,photo,fleet,a,inset,span,wave,offshore,q,heading,
                         course,lengthPt,p.cinema.y,range,fract(phase+.137*float(j)),wind,p.city.y,passenger);
        rgb=mix(rgb,boat,life);
    }
    return saturate(rgb);
}
