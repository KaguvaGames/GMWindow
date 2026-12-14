"""Writes the parts of the GMWindow demo project that are tedious by hand (never run gm-cli resourcetool):
- the extension .yy skeleton (only when missing: extgen patches its function list afterwards),
- every demo object / room / script .yy listed below, and the .yyp resource list,

    python tools/gen_project.py
"""
import json, os, re, uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRJ = os.path.join(ROOT, 'source', 'GMWindow_gml')
EXT = os.path.join(PRJ, 'extensions', 'GMWindow', 'GMWindow.yy')

# demo objects: name -> list of events (eventType, eventNum)
CREATE, STEP, DRAW, DRAW_GUI, OTHER_GAME_END, CLEANUP = (0, 0), (3, 0), (8, 0), (8, 64), (7, 3), (12, 0)
OBJECTS = {
    'obj_gw_app': [CREATE, STEP, DRAW_GUI],
    'obj_gw_menu': [CREATE, STEP, DRAW_GUI],
    'obj_gw_pet': [CREATE, STEP, DRAW, DRAW_GUI, CLEANUP],
    'obj_gw_tray': [CREATE, STEP, DRAW_GUI, CLEANUP],
    'obj_gw_monitors': [CREATE, STEP, DRAW_GUI, CLEANUP],
    'obj_gw_drop': [CREATE, STEP, DRAW_GUI, CLEANUP],
    'obj_gw_tests': [CREATE, STEP, DRAW, DRAW_GUI],
}
ROOMS = {  # room -> object placed in it
    'rm_gw_menu': ['obj_gw_app', 'obj_gw_menu'],
    'rm_gw_pet': ['obj_gw_pet'],
    'rm_gw_tray': ['obj_gw_tray'],
    'rm_gw_monitors': ['obj_gw_monitors'],
    'rm_gw_drop': ['obj_gw_drop'],
    'rm_gw_tests': ['obj_gw_tests'],
}
SCRIPTS = ['scr_gw_demo_ui', 'scr_gw_demo_checks']
EVENT_FILES = {CREATE: 'Create_0', STEP: 'Step_0', DRAW: 'Draw_0', DRAW_GUI: 'Draw_64', OTHER_GAME_END: 'Other_3', CLEANUP: 'CleanUp_0'}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def loose_json(text):
    return json.loads(re.sub(r',(\s*[}\]])', r'\1', text))


def obj_yy(name):
    evs = ''.join('    {"$GMEvent":"v1","%%Name":"","collisionObjectId":null,"eventNum":%d,"eventType":%d,"isDnD":false,"name":"","resourceType":"GMEvent","resourceVersion":"2.0",},\n' % (n, t) for (t, n) in OBJECTS[name])
    return ('{\n  "$GMObject":"",\n  "%%Name":"%s",\n  "eventList":[\n%s  ],\n  "managed":true,\n  "name":"%s",\n  "overriddenProperties":[],\n'
            '  "parent":{"name":"Objects","path":"folders/Demo/Objects.yy",},\n  "parentObjectId":null,\n  "persistent":%s,\n  "physicsAngularDamping":0.1,\n'
            '  "physicsDensity":0.5,\n  "physicsFriction":0.2,\n  "physicsGroup":1,\n  "physicsKinematic":false,\n  "physicsLinearDamping":0.1,\n'
            '  "physicsObject":false,\n  "physicsRestitution":0.1,\n  "physicsSensor":false,\n  "physicsShape":1,\n  "physicsShapePoints":[],\n'
            '  "physicsStartAwake":true,\n  "properties":[],\n  "resourceType":"GMObject",\n  "resourceVersion":"2.0",\n  "solid":false,\n'
            '  "spriteId":null,\n  "spriteMaskId":null,\n  "visible":true,\n}') % (name, evs, name, 'true' if name == 'obj_gw_app' else 'false')


def room_yy(name, objs):
    inst = []
    for i, o in enumerate(objs):
        iname = 'inst_%s_%d' % (name[3:], i)
        inst.append('{"$GMRInstance":"v4","%%Name":"%s","colour":4294967295,"frozen":false,"hasCreationCode":false,"ignore":false,"imageIndex":0,"imageSpeed":1.0,"inheritCode":false,"inheritedItemId":null,"inheritItemSettings":false,"isDnd":false,"name":"%s","objectId":{"name":"%s","path":"objects/%s/%s.yy",},"properties":[],"resourceType":"GMRInstance","resourceVersion":"2.0","rotation":0.0,"scaleX":1.0,"scaleY":1.0,"x":0.0,"y":0.0,}' % (iname, iname, o, o, o))
    order = ''.join('    {"name":"%s","path":"rooms/%s/%s.yy",},\n' % ('inst_%s_%d' % (name[3:], i), name, name) for i in range(len(objs)))
    views = ''.join('    {"hborder":32,"hport":768,"hspeed":-1,"hview":768,"inherit":false,"objectId":null,"vborder":32,"visible":false,"vspeed":-1,"wport":1366,"wview":1366,"xport":0,"xview":0,"yport":0,"yview":0,},\n' for _ in range(8))
    return ('{\n  "$GMRoom":"v1",\n  "%%Name":"%s",\n  "creationCodeFile":"",\n  "inheritCode":false,\n  "inheritCreationOrder":false,\n  "inheritLayers":false,\n'
            '  "instanceCreationOrder":[\n%s  ],\n  "isDnd":false,\n  "layers":[\n'
            '    {"$GMRInstanceLayer":"","%%Name":"Instances","depth":0,"effectEnabled":true,"effectType":null,"gridX":32,"gridY":32,"hierarchyFrozen":false,"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,"inheritVisibility":true,"instances":[\n        %s\n      ],"layers":[],"name":"Instances","properties":[],"resourceType":"GMRInstanceLayer","resourceVersion":"2.0","userdefinedDepth":false,"visible":true,},\n'
            '    {"$GMRBackgroundLayer":"","%%Name":"Background","animationFPS":15.0,"animationSpeedType":0,"colour":4281019179,"depth":100,"effectEnabled":true,"effectType":null,"gridX":32,"gridY":32,"hierarchyFrozen":false,"hspeed":0.0,"htiled":false,"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,"inheritVisibility":true,"layers":[],"name":"Background","properties":[],"resourceType":"GMRBackgroundLayer","resourceVersion":"2.0","spriteId":null,"stretch":false,"userdefinedAnimFPS":false,"userdefinedDepth":false,"visible":true,"vspeed":0.0,"vtiled":false,"x":0,"y":0,},\n'
            '  ],\n  "name":"%s",\n  "parent":{"name":"Rooms","path":"folders/Demo/Rooms.yy",},\n  "parentRoom":null,\n  "physicsSettings":{"inheritPhysicsSettings":false,"PhysicsWorld":false,"PhysicsWorldGravityX":0.0,"PhysicsWorldGravityY":10.0,"PhysicsWorldPixToMetres":0.1,},\n'
            '  "resourceType":"GMRoom",\n  "resourceVersion":"2.0",\n  "roomSettings":{"Height":768,"inheritRoomSettings":false,"persistent":false,"Width":1366,},\n  "sequenceId":null,\n'
            '  "views":[\n%s  ],\n  "viewSettings":{"clearDisplayBuffer":true,"clearViewBackground":false,"enableViews":false,"inheritViewSettings":false,},\n  "volume":1.0,\n}') % (
                name, order, ',\n        '.join(inst), name, views)


def script_yy(name, folder='folders/Demo/Scripts.yy', parent='Scripts'):
    return '{\n  "$GMScript":"v1",\n  "%%Name":"%s",\n  "isCompatibility":false,\n  "isDnD":false,\n  "name":"%s",\n  "parent":{"name":"%s","path":"%s",},\n  "resourceType":"GMScript",\n  "resourceVersion":"2.0",\n}' % (name, name, parent, folder)


def ext_option(name, display, default, desc, opt_type, label=False):
    return {"$GMExtensionOption": "", "%Name": name, "defaultValue": default, "description": desc, "displayName": display,
            "exportToINI": False, "extensionId": None, "guid": str(uuid.uuid5(uuid.NAMESPACE_URL, 'gmwindow/' + name)),
            "hidden": False, "listItems": [], "name": name, "optType": opt_type, "resourceType": "GMExtensionOption", "resourceVersion": "2.0"}


def make_extension():
    if os.path.exists(EXT):
        return
    proxies = [("GMWindow.dll", 6), ("libGMWindow.dylib", 1), ("libGMWindow.so", 7)]
    ext = {
        "$GMExtension": "", "%Name": "GMWindow", "androidactivityinject": None, "androidclassname": "GMWindow",
        "androidcodeinjection": "", "androidinject": None, "androidmanifestinject": None, "androidPermissions": [],
        "androidProps": True, "androidsourcedir": "", "author": "", "classname": "GMWindow", "copyToTargets": -1,
        "description": "Desktop window control: transparent / click-through windows, tray, hotkeys, monitors, file drop",
        "exportToGame": True, "extensionVersion": "1.0.0",
        "files": [
            {"$GMExtensionFile": "v1", "%Name": "", "constants": [], "copyToTargets": 194, "filename": "GMWindow.ext",
             "final": "", "functions": [], "init": "", "kind": 4, "name": "", "origname": "",
             "ProxyFiles": [{"$GMProxyFile": "", "%Name": n, "name": n, "resourceType": "GMProxyFile", "resourceVersion": "2.0", "TargetMask": m} for n, m in proxies],
             "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False},
        ],
        "gradleinject": None, "hasConvertedCodeInjection": True, "helpfile": "", "HTML5CodeInjection": "", "html5Props": False,
        "IncludedResources": [], "installdir": "", "iosCocoaPodDependencies": "", "iosCocoaPods": "",
        "ioscodeinjection": "", "iosdelegatename": "", "iosplistinject": "", "iosProps": True,
        "iosSystemFrameworkEntries": [], "iosThirdPartyFrameworkEntries": [],
        "license": "MIT", "maccompilerflags": "", "maclinkerflags": "", "macsourcedir": "", "name": "GMWindow",
        "options": [],
        "optionsFile": "options.json", "packageId": "", "parent": {"name": "GMWindow", "path": "folders/GMWindow.yy"},
        "productId": "", "resourceType": "GMExtension", "resourceVersion": "2.0", "sourcedir": "", "supportedTargets": 194,
        "tvosclassname": None, "tvosCocoaPodDependencies": "", "tvosCocoaPods": "", "tvoscodeinjection": "", "tvosdelegatename": None,
        "tvosmaccompilerflags": "", "tvosmaclinkerflags": "", "tvosplistinject": None, "tvosProps": False,
        "tvosSystemFrameworkEntries": [], "tvosThirdPartyFrameworkEntries": [],
    }
    write(EXT, json.dumps(ext, indent=2))
    write(os.path.join(os.path.dirname(EXT), 'GMWindow.ext'), '')


def make_demo():
    for o, evs in OBJECTS.items():
        d = os.path.join(PRJ, 'objects', o)
        write(os.path.join(d, o + '.yy'), obj_yy(o))
        for ev in evs:
            p = os.path.join(d, EVENT_FILES[ev] + '.gml')
            if not os.path.exists(p):
                write(p, '')
    for r, objs in ROOMS.items():
        write(os.path.join(PRJ, 'rooms', r, r + '.yy'), room_yy(r, objs))
    for s in SCRIPTS:
        write(os.path.join(PRJ, 'scripts', s, s + '.yy'), script_yy(s))
        p = os.path.join(PRJ, 'scripts', s, s + '.gml')
        if not os.path.exists(p):
            write(p, '')
    api = os.path.join(PRJ, 'scripts', 'GMWindow_API')
    write(os.path.join(api, 'GMWindow_API.yy'), script_yy('GMWindow_API', 'folders/GMWindow.yy', 'GMWindow'))
    if not os.path.exists(os.path.join(api, 'GMWindow_API.gml')):
        write(os.path.join(api, 'GMWindow_API.gml'), '')


def make_yyp():
    res = [('ExtensionCore', 'extensions/ExtensionCore/ExtensionCore.yy'),
           ('GMWindow', 'extensions/GMWindow/GMWindow.yy'),
           ('ExtensionCore_api', 'scripts/ExtensionCore_api/ExtensionCore_api.yy'),
           ('ExtensionCore_exports', 'scripts/ExtensionCore_exports/ExtensionCore_exports.yy'),
           ('GMWindow_API', 'scripts/GMWindow_API/GMWindow_API.yy')]
    res += [(o, 'objects/%s/%s.yy' % (o, o)) for o in OBJECTS]
    res += [(r, 'rooms/%s/%s.yy' % (r, r)) for r in ROOMS]
    res += [(s, 'scripts/%s/%s.yy' % (s, s)) for s in SCRIPTS]
    lines = ''.join('    {"id":{"name":"%s","path":"%s",},},\n' % r for r in res)
    rooms = ''.join('    {"roomId":{"name":"%s","path":"rooms/%s/%s.yy",},},\n' % (r, r, r) for r in ROOMS)
    folders = [('ExtensionCore', 'folders/ExtensionCore.yy'), ('GMWindow', 'folders/GMWindow.yy'), ('Demo', 'folders/Demo.yy'),
               ('Objects', 'folders/Demo/Objects.yy'), ('Rooms', 'folders/Demo/Rooms.yy'), ('Scripts', 'folders/Demo/Scripts.yy')]
    fl = ''.join('    {"$GMFolder":"","%%Name":"%s","folderPath":"%s","name":"%s","resourceType":"GMFolder","resourceVersion":"2.0",},\n' % (n, p, n) for n, p in folders)
    inc = ''.join('    {"$GMIncludedFile":"","%%Name":"%s","CopyToMask":-1,"filePath":"datafiles","name":"%s","resourceType":"GMIncludedFile","resourceVersion":"2.0",},\n' % (n, n)
                  for n in sorted(os.listdir(os.path.join(PRJ, 'datafiles'))) if not n.startswith('.')) if os.path.isdir(os.path.join(PRJ, 'datafiles')) else ''
    yyp = ('{\n  "$GMProject":"v1",\n  "%%Name":"GMWindow",\n  "AudioGroups":[\n'
           '    {"$GMAudioGroup":"v1","%%Name":"audiogroup_default","exportDir":"","name":"audiogroup_default","resourceType":"GMAudioGroup","resourceVersion":"2.0","targets":-1,},\n'
           '  ],\n  "configs":{"children":[],"name":"Default",},\n  "defaultScriptType":0,\n  "Folders":[\n%s  ],\n  "ForcedPrefabProjectReferences":[],\n'
           '  "IncludedFiles":[\n%s  ],\n  "isEcma":false,\n  "LibraryEmitters":[],\n  "MetaData":{\n    "IDEVersion":"2024.14.4.222",\n  },\n'
           '  "name":"GMWindow",\n  "resources":[\n%s  ],\n  "resourceType":"GMProject",\n  "resourceVersion":"2.0",\n  "RoomOrderNodes":[\n%s  ],\n'
           '  "templateType":"game",\n  "TextureGroups":[\n'
           '    {"$GMTextureGroup":"","%%Name":"Default","autocrop":true,"border":2,"compressFormat":"bz2","customOptions":"","directory":"","groupParent":null,"isScaled":true,"loadType":"default","mipsToGenerate":0,"name":"Default","resourceType":"GMTextureGroup","resourceVersion":"2.0","targets":-1,},\n'
           '  ],\n}') % (fl, inc, lines, rooms)
    write(os.path.join(PRJ, 'GMWindow.yyp'), yyp)


if __name__ == '__main__':
    make_extension()
    make_demo()
    make_yyp()
    print('ok')
