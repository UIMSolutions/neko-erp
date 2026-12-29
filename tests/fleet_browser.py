"""Optional Chromium regression on the disposable fleet HTTP test target."""
import os
import pathlib
from playwright.sync_api import sync_playwright, expect
from test_target import test_base_url

if not os.environ.get('NEKO_PG_DSN'):
    raise SystemExit('A disposable PostgreSQL backend is required')
origin = test_base_url()
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
tenant = 'van-' + uuid.uuid4().hex[:8]
call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), login('system'))
call('organizations', dict(id='team', name='Team', parent='', active=True), login(tenant))

with sync_playwright() as pwright:
    browser = pwright.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'))
    page = browser.new_page()
    page.set_default_timeout(8000)
    page.route('**/*', lambda r: r.continue_() if r.request.url.startswith(origin + '/') else r.abort())
    page.goto(origin + '/apps/automotive/')
    page.fill('[name=tenant]', tenant)
    page.fill('[name=user]', 'admin')
    page.fill('[name=password]', pw)
    page.press('[name=password]', 'Enter')
    page.fill('#fleetNumber', 'van-01')
    page.fill('#fleetModel', 'Van <Test>')
    page.fill('#fleetPlate', 'AB CD 123')
    page.select_option('#fleetOwner', 'team')
    page.click('#vehicleCreate button')
    expect(page.locator('#fleetVehicle option')).to_contain_text('VAN-01 · Van <Test>')
    expect(page.locator('#fleetVehicle test')).to_have_count(0)
    expect(page.locator('#fleetAssign')).to_be_visible()
    page.fill('#fleetStart', '2028-02-28')
    page.fill('#fleetEnd', '2028-02-29')
    expect(page.locator('#fleetAssign')).to_have_count(0)
    page.click('#fleetCheck button')
    page.select_option('#fleetTarget', 'team')
    page.click('#fleetAssign')
    expect(page.locator('#fleetResult')).to_contain_text('2028-02-28 – 2028-02-29 · team')
    page.on('dialog', lambda dialog: dialog.accept())
    page.click('#fleetResult button')
    expect(page.locator('#fleetAssign')).to_be_visible()
    expect(page.locator('#error')).to_be_hidden()
    browser.close()
print('Fleet UI: registration, range selection, assignment and cancellation passed')
