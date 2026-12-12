"""Run from the resource root with Python Playwright and local Chromium."""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from playwright.sync_api import sync_playwright
import os

class Handler(SimpleHTTPRequestHandler):
    def log_message(self,*args):
        pass

server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
Thread(target=server.serve_forever,daemon=True).start()
url=f'http://127.0.0.1:{server.server_port}/ui/'
errors=[]
with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path=os.getenv('CHROME_PATH','/usr/bin/chromium'))
    page=browser.new_page(reduced_motion='reduce')
    page.set_default_timeout(3000)
    page.on('console',lambda m: errors.append(m.text) if m.type=='error' else None)
    page.on('pageerror',lambda e: errors.append(str(e)))
    page.on('request',lambda r: errors.append(r.url) if not r.url.startswith(url) else None)
    def click(key):
        page.locator(f'[data-go="{key}"]').first.click()
    def check():
        assert 'undefined' not in page.locator('body').inner_text()
        assert page.evaluate("""() => [...document.querySelectorAll('main,header,nav,#view,footer,dialog[open]')]
          .every(el=>el.scrollWidth<=el.clientWidth+1 && el.getBoundingClientRect().bottom<=innerHeight+1)""")
    page.goto(url)
    assert not page.locator('main').is_visible() and not page.locator('button:visible').count()
    for w,h in [(1920,1080),(1600,900),(1366,768),(1280,720)]:
        page.set_viewport_size(dict(width=w,height=h))
        page.goto(url+'?preview')
        page.wait_for_selector('.scene')
        page.evaluate('document.fonts.ready')
        check()
        assert page.evaluate('view.scrollHeight<=view.clientHeight+1')
        for key in ['activities','passport','santa','events','advent','overview']:
            click(key)
            check()
        click('item:Fair')
        click('gps:0')
        assert 'Preview' in page.inner_text('#notice')
        click('act:0')
        assert 'Too far' in page.inner_text('#notice')
        click('activities')
        click('item:Photos')
        assert 'offline' in page.inner_text('#notice')
        click('item:Charity')
        click('cash')
        page.fill('dialog input','-1')
        click('confirm')
        assert 'whole number' in page.inner_text('dialog')
        page.keyboard.press('Escape')
        click('itemGift:0')
        click('back')
        click('advent')
        click('day:11')
        click('confirm')
        assert 'Preview' in page.inner_text('dialog')
        click('back')
        click('shop:0')
        click('back')
        click('santa')
        for key in ('journal','osgps','osact'):
            click(key)
            assert page.is_visible('#notice')
        click('events')
        click('item:Celebration')
        check()
        page.keyboard.press('Escape')
        assert page.is_hidden('main')
        print('PASS',w,h)
    page.goto(url+'?preview&tutorial')
    page.wait_for_selector('dialog[open]')
    click('back')
    click('close')
    page.click('#launch')
    assert not page.is_visible('dialog')
    click('guide')
    click('confirm')
    click('overview')
    page.keyboard.press('ArrowRight')
    page.keyboard.press('Enter')
    assert page.is_visible('.activities')
    page.evaluate("""() => {
      window.buttons=[];
      Object.defineProperty(navigator,'getGamepads',{value:()=>[{buttons:window.buttons}]});
    }""")
    for i in [15,0]:
        page.evaluate('i=>window.buttons[i]={pressed:true}',i)
        page.wait_for_timeout(90)
        page.evaluate('window.buttons=[]')
        page.wait_for_timeout(90)
    assert page.is_visible('.advent')
    page.evaluate("fixture.mock.tabs={activities:false,santa:false,advent:false,passport:false}")
    click('close')
    page.click('#launch')
    assert page.locator('nav button').count()==2
    click('events')
    click('item:Celebration')
    assert page.is_visible('.activity')
    print('PASS guide, controller edges and tab filtering')
    page.add_init_script("""window.GetParentResourceName=()=>'hsc_winterfest';
      window.calls=[];
      window.fetch=async(url,opts)=>{
        let key=url.split('/').pop();
        calls.push([key,JSON.parse(opts.body)]);
        const result=key==='wfDashboard'?{ok:true,passport:{ok:true,modules:{}}}:
          key==='wfActivity'?{ok:true,info:{key:'Fair',title:'Fair',kind:'fair',nodes:[{id:'wheel',label:'Wheel'}]}}:
          key==='wfAction'?{ok:false,message:'Move closer.'}:{ok:true};
        return {ok:true,json:async()=>result};
      };""")
    page.goto(url+'?preview')
    assert not page.is_visible('main')
    page.evaluate("""window.postMessage({type:'prepare'},'*')""")
    page.wait_for_function('calls.length===1')
    page.evaluate("""window.postMessage({type:'open',catalog:[{key:'Fair',title:'Fair',kind:'fair'}]},'*')""")
    click('item:Fair')
    click('gps:wheel')
    click('act:wheel')
    assert 'Move closer' in page.inner_text('#notice')
    click('close')
    assert page.evaluate('calls.map(x=>x[0])')==['wfReady','wfVisible','wfDashboard','wfActivity','wfWaypoint','wfAction','wfClose']
    assert page.evaluate('calls[5][1]')=={'name':'Fair','id':'wheel'}
    assert not page.is_visible('main')
    assert not errors,errors
    print('PASS mocked NUI transport, no external requests or console errors')
    browser.close()
server.shutdown()
