"""Send test events only to the disposable Aseprite process."""
from pathlib import Path
from zipfile import ZipFile
import time, os, subprocess, ctypes, sys, json, math
import win32service, win32process, win32event, win32api

# Never switch the user's input desktop or let test windows take focus.
run_id=f'{time.time_ns()}{os.getpid()}'
desktop_name=f'ToolWheelTest{run_id}'
desktop=win32service.CreateDesktop(desktop_name,0,0x1ff,None)
desktop.SetThreadDesktop()
from PIL import Image
import win32gui as gui, win32ui

ctypes.windll.user32.SetProcessDPIAware()
root=Path(__file__).resolve().parents[1]
run=root/'build'/run_id
profile=run/'profile'
profile.mkdir(parents=True)
ini=profile/'aseprite.ini'
multi='single' not in sys.argv
language=next((v for v in ('ru','de') if v in sys.argv),'en')
ini.write_text('[general]\nlanguage = '+language+'\nscreen_scale = 2\n[theme]\nselected = default-dark\n'
               '[experimental]\nmultiple_windows = '+str(multi).lower()+'\n')
version=json.loads((root/'extension/package.json').read_text(encoding='utf-8'))['version']
with ZipFile(root/'dist'/f'Tool-Wheel-{version}.aseprite-extension') as z:
    z.extractall(profile/'extensions'/'radial-tool-wheel')
ext=profile/'extensions/radial-tool-wheel'
def option(key,default=''):
    return next((s.split('=',1)[1] for s in sys.argv if s.startswith(key+'=')),default)
fan=option('fan')
if fan and 'defaults' not in sys.argv:
    order=','.join(dict.fromkeys([fan,'pencil','eraser','move','paint_bucket','hand']))
    content='return { order="'+order+'"'
    if option('row'):
        content+=', row_'+fan+'="'+option('row')+'"'
    if option('delay'):
        content+=', delay='+str(int(option('delay')))
    (ext/'__pref.lua').write_text(content+' }')
if 'actions' in sys.argv:
    directory=profile/'extensions/radial-tool-wheel'
    with (directory/'main.lua').open('a', encoding='utf-8') as out:
        out.write('\n'+(root/'tests/actions.lua').read_text(encoding='utf-8'))
if option('profile'):
    (ext/'__pref.lua').write_bytes((root/'build'/option('profile')/'profile/extensions/radial-tool-wheel/__pref.lua').read_bytes())
if 'reload' in sys.argv:
    source=root/'build'/sys.argv[sys.argv.index('reload')+1]/'profile/extensions/radial-tool-wheel/__pref.lua'
    (profile/'extensions/radial-tool-wheel/__pref.lua').write_bytes(source.read_bytes())
startup=win32process.STARTUPINFO()
startup.lpDesktop=desktop_name
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow=0
flags=['--script-param','state=1'] if 'state' in sys.argv else []
if fan:
    flags+=['--script-param','check='+fan]
if option('coverage'):
    flags+=['--script-param','coverage='+option('coverage')]
script='gui.lua'
args=[r'C:\Program Files\Aseprite\Aseprite.exe',*flags,'--script',str(root/'tests'/script)]
process,thread,pid,tid=win32process.CreateProcess(args[0],subprocess.list2cmdline(args),None,None,
    False,0,dict(os.environ,ASEPRITE_USER_FOLDER=str(profile)),str(root),startup)
print(run, pid, flush=True)

def wait_for_exit():
    assert win32event.WaitForSingleObject(process,10000)==win32event.WAIT_OBJECT_0, 'timeout'
    assert win32process.GetExitCodeProcess(process)==0

def windows():
    result=[]
    def add(h,_):
        if gui.IsWindowVisible(h) and win32process.GetWindowThreadProcessId(h)[1]==pid and gui.GetClientRect(h)[2]>100:
            result.append((h,gui.GetWindowText(h),gui.GetClientRect(h)[2:],gui.GetWindowRect(h)))
    gui.EnumWindows(add,None)
    return result

def snap(h,name,region=None):
    a,b,c,d=gui.GetWindowRect(h)
    w,hgt=c-a,d-b
    dc=gui.GetWindowDC(h)
    src=win32ui.CreateDCFromHandle(dc)
    dst=src.CreateCompatibleDC()
    bmp=win32ui.CreateBitmap()
    bmp.CreateCompatibleBitmap(src,w,hgt)
    dst.SelectObject(bmp)
    if ctypes.windll.user32.PrintWindow(h,dst.GetSafeHdc(),2):
        img=Image.frombuffer('RGB',(w,hgt),bmp.GetBitmapBits(True),'raw','BGRX',0,1)
        img.save(run/(name+'.png'))
        if region:
            left,top,width,height=region
            capture=src.CreateCompatibleDC()
            detail=win32ui.CreateBitmap()
            detail.CreateCompatibleBitmap(src,width,height)
            capture.SelectObject(detail)
            capture.BitBlt((0,0),(width,height),dst,(left,top),0x00CC0020)
            Image.frombuffer('RGB',(width,height),detail.GetBitmapBits(True),'raw','BGRX',0,1).save(run/'wheel.png')
            capture.DeleteDC()
            gui.DeleteObject(detail.GetHandle())
    dst.DeleteDC()
    src.DeleteDC()
    gui.ReleaseDC(h,dc)
    gui.DeleteObject(bmp.GetHandle())

def post(h,msg,x,y,flags=0):
    assert win32process.GetWindowThreadProcessId(h)[1]==pid
    gui.PostMessage(h,msg,flags,(y<<16)+x)
    time.sleep(.09)

def click(h,x,y,right=False,shift=0):
    assert win32process.GetWindowThreadProcessId(h)[1]==pid
    for msg,flags in [(0x200,0),(0x204 if right else 0x201,2 if right else 1),
                      (0x205 if right else 0x202,0)]:
        if msg==0x202 and not gui.IsWindow(h): break
        gui.PostMessage(h,msg,flags|shift,(y<<16)+x)
    time.sleep(.24)

try:
    if 'actions' in sys.argv:
        wait_for_exit()
        result=next(line for line in ini.read_text(encoding='utf-8').splitlines() if line.startswith("font ="))
        print(result)
        assert result.startswith("font = PASS")
        raise SystemExit
    for _ in range(120):
        main=next((w for w in windows() if 'Aseprite v' in w[1] and 'Sprite' in w[1]),None)
        if main: break
        time.sleep(.05)
    assert main, windows()
    time.sleep(.72)
    h=main[0]
    x,y=main[2][0]//2,main[2][1]*2//5
    if 'normal' in sys.argv:
        click(h,x,y,right=True)
        snap(h,"normal")
        time.sleep(.25)
        windows()
        wait_for_exit()
        assert 'font = ok-pencil-true-1' in ini.read_text(encoding='utf-8')
        print("PASS ordinary RMB, background pixel")
        raise SystemExit
    if 'edge' in sys.argv:
        x=main[2][0]-74
    if 'release' in sys.argv:
        # A single down event in the main window, with no intermediate up.
        gui.PostMessage(h,0x200,4,(y<<16)+x)
        gui.PostMessage(h,0x204,6,(y<<16)+x)
    else:
        click(h,x,y,right=True,shift=4)
    time.sleep(.4)
    for _ in range(30):
        ws=windows()
        popup=next((w for w in ws if w[1]=='' and w[2][0]>=main[2][0]-16),None) if multi else main
        if popup: break
        time.sleep(.05)
    assert popup, ws
    target=popup[0]
    snap(target,'opened')
    press=gui.ClientToScreen(h,(x,y))
    center=gui.ClientToScreen(h,(min(x,main[2][0]-180),y))
    x,y=gui.ScreenToClient(target,center)
    if 'settings' in sys.argv: dx,dy=0,0
    elif 'reload' in sys.argv: dx,dy=-59,34
    elif 'turn' in sys.argv: dx,dy=-384,-104
    elif 'far' in sys.argv: dx,dy=240,314
    else: dx,dy=40,54
    if 'release' in sys.argv:
        if 'still' in sys.argv:
            x,y=gui.ScreenToClient(target,press)
            dx,dy=0,0
        # Use the test window's actual geometry without foregrounding it.
        dest=gui.ClientToScreen(target,(x+dx,y+dy))
        if fan:
            count=int(option('count','2'))
            slot=int(option('slot','1'))
            angle=(slot-(count+1)/2)*min(.68,math.pi/count)+float(option('axis','0'))
            radius=310 if 'far' in sys.argv else 142
            dx,dy=round(radius*math.sin(angle)),round(-radius*math.cos(angle))
            inner=float(option('axis','0'))
            ix,iy=x+round(68*math.sin(inner)),y-round(68*math.cos(inner))
            if 'overshoot' in sys.argv:
                # Cross the parent and wait beyond its edge, or skip it entirely.
                if 'skip' not in sys.argv:
                    gui.PostMessage(target,0x200,6,(iy<<16)+ix)
                    time.sleep(.045)
                post(target,0x200,x+dx,y+dy,6)
                time.sleep(.22)
                snap(target,'outside',(x-248,y-226,496,480))
            elif 'flick' not in sys.argv:
                post(target,0x200,ix,iy,6)
                time.sleep(.28)
                snap(target,'armed',(x-248,y-226,496,480))
            if 'inner' in sys.argv: dx,dy=ix-x,iy-y
            dest=gui.ClientToScreen(target,(x+dx,y+dy))
            if 'sweep' in sys.argv:
                # Move diagonally through a neighbouring inner sector.
                for step in range(1,11):
                    tx=ix+round((x+dx-ix)*step/10)
                    ty=iy+round((y+dy-iy)*step/10)
                    gui.PostMessage(target,0x200,6,(ty<<16)+tx)
                    time.sleep(.013)
            press=dest
        if 'turn' in sys.argv:
            post(target,0x200,x+240,y+314,6)
            post(target,0x200,x,y+340,6)
            press=gui.ClientToScreen(target,(x-280,y+270))
        # A flick must release before the hover delay, including under load.
        for i in range(1,1 if ('flick' in sys.argv or 'overshoot' in sys.argv) else 6):
            point=tuple(a+(b-a)*i//5 for a,b in zip(press,dest))
            tx,ty=gui.ScreenToClient(target,point)
            assert 0<=tx<popup[2][0] and 0<=ty<popup[2][1]
            post(target,0x200,tx,ty,6)
    else:
        post(target,0x200,x+dx,y+dy)
    detail=(x-211,y-204,422,396) if fan and 'defaults' in sys.argv else None
    if 'flick' not in sys.argv: snap(target,'hover',detail)
    if 'esc' in sys.argv:
        gui.PostMessage(target,0x100,27,0x10001)
        time.sleep(.15)
    elif 'release' in sys.argv:
        if 'back' in sys.argv:
            dest=gui.ClientToScreen(target,(x,y))
            post(target,0x200,x,y,6)
        if multi: assert gui.IsWindowVisible(target)
        # Queue the last move and the release in the same event batch, so
        # unrelated real cursor motion cannot intervene during a sleep.
        endx,endy=gui.ScreenToClient(target,dest)
        gui.PostMessage(target,0x200,6,(endy<<16)+endx-2)
        gui.PostMessage(target,0x200,6,(endy<<16)+endx)
        post(target,0x205,endx,endy,4)
        if 'still' in sys.argv:
            assert gui.IsWindowVisible(target)
            gui.PostMessage(target,0x100,27,0x10001)
    else: click(target,x+dx,y+dy)
    time.sleep(.5)
    ws=windows()
    if option('coverage'):
        click(h,main[2][0]//2,main[2][1]*2//5)
        ws=windows()
    if fan=='text' or fan=='slice':
        dialog=next((w for w in ws if w[0]!=h and w[1] and 'Aseprite' not in w[1]),None)
        if dialog:
            print(dialog[1].encode('ascii','replace'))
            snap(dialog[0],'native')
            gui.PostMessage(dialog[0],0x100,27,0x10001)
            time.sleep(.15)
            ws=windows()
        if fan=='text': assert dialog and 'Text' in dialog[1]
    for i,w in enumerate(ws): snap(w[0],'picked'+str(i))
    if multi: assert not gui.IsWindow(target) or not gui.IsWindowVisible(target)
    if 'settings' in sys.argv:
        title='Колесо инструментов' if language=='ru' else 'Tool Wheel'
        settings=next(w[0] for w in ws if w[1]==title)
        snap(settings,'settings')
        if 'edit' in sys.argv:
            if 'base' not in sys.argv: click(settings,598,163) # pencil
            click(settings,330,447)
            for i,w in enumerate(windows()):
                if w[2][0]<1800: snap(w[0],'edit'+str(i))
            opts=next(w for w in windows() if ' / ' in w[1])
            snap(opts[0],'options')
            if 'custom' in sys.argv:
                click(opts[0],395,181)
                combo=next(w for w in windows() if w[1]=='' and w[2][1]<220 and w[2][0]>200)
                snap(combo[0],'choices')
                click(combo[0],85,combo[2][1]-14)
                click(opts[0],565,182)
                # Set a different size from the default, using only the test window.
                for vk,scan in [(0x23,0x4f),(8,14),(0x37,8)]:
                    gui.PostMessage(opts[0],0x100,vk,(scan<<16)|1)
                    gui.PostMessage(opts[0],0x101,vk,(scan<<16)|0xc0000001)
                time.sleep(.15)
                snap(opts[0],'configured')
                click(opts[0],420,341)
            elif 'clear' in sys.argv:
                click(opts[0],105,340)
                click(opts[0],420,341)
            else: gui.PostMessage(opts[0],0x100,27,0x10001)
            time.sleep(.12)
        else:
            click(settings,100,145) # eyedropper
            click(settings,175,400) # earlier
        snap(settings,'changed')
        click(settings,565 if 'cancel' in sys.argv else 338,525)
        windows()
    wait_for_exit()
    expected='pencil' if any(a in sys.argv for a in ('settings','esc','still','back')) else ('eyedropper' if 'reload' in sys.argv else 'eraser')
    if 'turn' in sys.argv: expected='paint_bucket'
    modified='true' if 'state' in sys.argv or (option('coverage') and fan=='paint_bucket') else 'false'
    result=next(line for line in ini.read_text(encoding='utf-8').splitlines() if line.startswith("font ="))
    if fan:
        print(result)
        expected=option('expect',fan)
        assert result==f'font = ok-{expected}-{modified}-0', result
        raise SystemExit
    assert f'font = ok-{expected}-{modified}-0' == result, result
    print("PASS",expected,"no change to sprite")
    if 'settings' in sys.argv and 'edit' not in sys.argv:
        assert 'rectangular_marquee,pencil,eraser,move,eyedropper,paint_bucket' in (profile/'extensions/radial-tool-wheel/__pref.lua').read_text()
    if 'cancel' in sys.argv:
        assert not (ext/'__pref.lua').exists() or 'row_pencil=' not in (ext/'__pref.lua').read_text()
    elif 'custom' in sys.argv or 'clear' in sys.argv:
        saved=(ext/'__pref.lua').read_text()
        row='perfect_on,perfect_off,size=7' if 'custom' in sys.argv else ''
        assert f'row_pencil="{row}"' in saved, saved
finally:
    if win32event.WaitForSingleObject(process,0)==win32event.WAIT_TIMEOUT:
        win32api.TerminateProcess(process,1)
