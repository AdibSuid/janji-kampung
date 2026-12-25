"""Original cast, shared deform skeleton. Local +Y points up and -Z is forward."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
import atelier as a
from atelier import loft, pod, sweep, patch, plank, rgb, bpy, sin, cos, pi
cast=[
 ('Mat','147d77','283948','ba784e','183841',1,1),
 ('Timah','216865','553349','b87a53','edb842',.91,1.12),
 ('Din','f5e1ba','514938','a06643','efe6c8',.97,1.2),
 ('Lan','b54633','263f53','ae704b','b83b22',.99,.95),
 ('Zaleha','87445e','562f4c','c1825a','e89175',.94,1.07),
 ('Rahim','355564','242c3c','9f613c','db9544',1.04,1.12),
 ('Suri','70803b','453932','be8252','d39b46',.96,.96)]
def skin_model(name,bones):
    obj=a.mesh(name)
    arm=bpy.data.armatures.new('Rangka')
    rig=bpy.data.objects.new('Rangka',arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    for joint,(x,y,z,parent) in bones.items():
        b=arm.edit_bones.new(joint)
        b.head=x,-z,y
        b.tail=x,-z,y+.09
        b.roll=0
        if parent:b.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.parent=rig
    mod=obj.modifiers.new('Skin','ARMATURE')
    mod.object=rig
    groups={k:obj.vertex_groups.new(name=k) for k in bones}
    for i,group in enumerate(a.weights):
        for key,w in (group if isinstance(group,dict) else {group:1}).items():
            groups[key].add([i],w,'REPLACE')
    a.export(name.lower())

extras=[
 ('Penjaja','b16a3b','284742','8d563a','3c5b73',1,1),
 ('Peniaga','406080','284347','b8794f','7bb8a7',1,1),
 ('Tetamu','733c36','334256','a96a50','c6a355',1,1),
 ('Jiran','d69872','783c4d','93593e','b3404d',1,1)]
for name,shirt,pants,skin,hat,height,width in cast+extras:
    if '--extras' in sys.argv and name not in [person[0] for person in extras]:continue
    a.start(190)
    female=name in ['Timah','Zaleha','Suri','Peniaga','Jiran']
    cream='ffe4af'; dark='231e23'; hair='302329'
    bones={'Pelvis':(0,.87,0,None),'Spine':(0,.98,0,'Pelvis'),'Head':(0,1.43,0,'Spine')}
    a.group='Spine'
    # Tailored shirt, folded hem and contrasting piping.
    base=.71 if female else .83
    loft([(base,.231,.154,0,0),(base+.035,.232,.156,0,0),(.95,.193,.133,0,0),(1.01,.186,.13,0,0),(1.22,.208,.157,0,-.011),(1.34,.225,.136,0,0),(1.403,.146,.094,0,0),(1.413,.09,.09,0,0)],
         [cream if female or name=='Mat' else rgb(shirt,.7),shirt,rgb(shirt,.82),shirt,shirt,shirt,hat],16)
    loft([(1.355,.087,.079,0,0),(1.5,.078,.077,0,0)],skin,12)
    for side in [-1,1]:
        patch([(0,1.36,-.144),(.11*side,1.414,-.063),(.073*side,1.303,-.171)],rgb(shirt,1.38))
    for i in range(3):
        pod((0,1.326-i*.048,-.153-i*.009),(.008,.008,.007),cream,5,3)
    if name=='Mat':
        # Cross-body handwoven fishing satchel, brass fastening, contrasting stripes.
        for side in [-1,1]:
            sweep([(-.16,1.366,.107*side),(-.065,1.232,.18*side),(.09,1.04,.144*side),(.226,.89,.104*side)],.027,'623e2d',6)
        sweep([(-.16,1.37,-.11),(-.16,1.42,0),(-.16,1.37,.11)],.027,'623e2d')
        loft([(.71,.092,.106,.237,.052),(.746,.12,.15,.237,.052),(.918,.12,.15,.237,.052),(.982,.09,.137,.237,.052)],['995022','e39635','f5c757'],12)
        for i in range(3):
            loft([(.75+i*.024,.121,.152,.237,.052),(.762+i*.024,.122,.152,.237,.052)],['b35c2b','ffe2a2','9e5528'][i],12)
        plank((.25,.9,.204),(.037,.08,.014),'844927')
        pod((.25,.884,.218),(.016,.016,.009),'ffdf76')
        for i in [-1,1]:
            patch([(0,1.224,.171),(.108*i,1.292,.14),(0,1.35,.144)],'278d82')
    if name=='Rahim':
        plank((0,1.054,-.169),(.347,.49,.04),'72513a')
        plank((0,.954,-.193),(.28,.14,.02),'946846')
    if female:
        for i in range(15):
            theta=i*2*pi/15
            def motif(t,y):return (.236*cos(t),y,.161*sin(t))
            patch([motif(theta,.76),motif(theta-.13,.81),motif(theta,.86),motif(theta+.13,.81)],hat)
    a.group='Head'
    # Jaw, cheeks, nose, ears, eyes with separate eyelids and catchlights.
    loft([(1.425,.054,.067,0,-.043),(1.456,.094,.1,0,-.027),(1.527,.128,.133,0,-.009),(1.62,.135,.132,0,.004),(1.704,.113,.115,0,.01),(1.744,.038,.043,0,.01)],skin,16)
    pod((0,1.527,-.143),(.025,.025,.024),rgb(skin,.95))
    for side in [-1,1]:
        x=side*.057
        pod((side*.128,1.533,0),(.027,.043,.025),skin)
        pod((x,1.56,-.128),(.028,.018,.008),'ffe4c6')
        pod((x,1.56,-.136),(.014,.019,.008),dark)
        pod((x-.004,1.568,-.144),(.004,.005,.002),'fff6df',5,3)
        sweep([(side*.024,1.598,-.14),(x,1.608,-.13),(side*.09,1.596,-.101)],[.007,.01,.005],hair,5)
    sweep([(-.039,1.494,-.129),(0,1.485,-.14),(.039,1.494,-.129)],[.004,.006,.004],'6f392e',5)
    if name in ['Din','Rahim','Tetamu']:
        sweep([(-.056,1.5,-.124),(0,1.509,-.144),(.056,1.5,-.124)],[.008,.018,.008],hair)
    if female:
        scarf=hat if name!='Suri' else 'e1ac6b'
        loft([(1.29,.225,.154,0,.019),(1.37,.211,.157,0,.013),(1.5,.154,.124,0,.046),(1.655,.154,.14,0,.014),(1.744,.12,.115,0,0),(1.789,.042,.048,0,0)],scarf,16)
        sweep([(-.158,1.396,-.09),(0,1.247,-.181),(.158,1.396,-.09)],.031,scarf)
        for side in [-1,1]:
            sweep([(0,1.685,-.117),(.116*side,1.616,-.105),(.134*side,1.527,-.041),(.172*side,1.385,-.1)],[.042,.046,.039,.057],scarf,8,True)
        if name=='Suri':
            loft([(1.694,.344,.344,0,0),(1.718,.341,.341,0,0),(1.812,.165,.165,0,0),(1.89,.03,.03,0,0)],['77462a','deb356','e7c578'],18,False)
    else:
        loft([(1.527,.125,.09,0,.051),(1.62,.149,.134,0,.014),(1.704,.135,.136,0,0),(1.764,.029,.048,0,0)],hair,14)
        if name in ['Mat','Lan','Din','Penjaja']:
            if name!='Din':
                sign=-1 if name=='Mat' else 1
                pod((0,1.65,sign*.121),(.148,.016,.122),hat,14,4)
            loft([(1.628,.146,.153,0,0),(1.651,.15,.153,0,0),(1.719,.135,.14,0,0),(1.76,.102,.113,0,0),(1.78,.03,.033,0,0)],['d89c44' if name=='Mat' else hat,hat,hat,hat],14)
            if name=='Mat':
                pod((0,1.703,-.145),(.031,.027,.006),'e7b855')
                plank((0,1.652,.158),(.085,.023,.012),'c09961')
    for sign,side in [(-1,'L'),(1,'R')]:
        arm='Arm'+side; fore='Elbow'+side; thigh='Leg'+side; shin='Knee'+side; ankle='Foot'+side
        x=sign*.103
        bones[arm]=(.216*sign,1.319,0,'Spine')
        bones[fore]=(.272*sign,1.029,0,arm)
        bones[thigh]=(x,.863,0,'Pelvis')
        bones[shin]=(x,.477,-.012,thigh)
        bones[ankle]=(x,.12,0,shin)
        a.group=arm
        loft([(1.045,.077,.078,.27*sign,0),(1.083,.081,.086,.264*sign,0),(1.27,.092,.099,.237*sign,0),(1.36,.062,.069,.213*sign,0),(1.38,.026,.031,.195*sign,0)],[cream,shirt,shirt,shirt])
        a.group=fore
        loft([(.766,.041,.04,.278*sign,-.045),(.936,.067,.066,.274*sign,-.013),(1.03,.062,.067,.272*sign,0,{arm:.49,fore:.51}),(1.137,.065,.071,.26*sign,0,arm)],shirt if female else skin)
        pod((.279*sign,.728,-.052),(.046,.083,.053),skin)
        pod((.25*sign,.737,-.089),(.025,.041,.028),skin,6,4)
        a.group=thigh
        loft([(.168,.073,.079,x,0,shin),(.24,.073,.08,x,0,shin),(.39,.085,.095,x,0,shin),(.47,.081,.089,x,-.013,{thigh:.5,shin:.5}),(.549,.096,.106,x,-.006),(.786,.105,.112,x,.002),(.915,.079,.09,x*.82,0)],[rgb(pants,1.31),pants,pants,rgb(pants,.84),pants,pants])
        a.group=ankle
        sole='e0c49a' if name in ['Lan','Mat'] else '362827'
        loft([(.01,.084,.166,x,-.05),(.049,.086,.169,x,-.05),(.095,.078,.151,x,-.051),(.14,.067,.083,x,.006),(.202,.059,.062,x,.006)],[sole,dark,'3b3633',skin],12)
        sweep([(x-.069,.089,-.101),(x,.14,-.089),(x+.069,.089,-.101)],.015,hat)
    skin_model(name,bones)
