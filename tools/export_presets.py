#!/usr/bin/env python3
"""Writes game/export_presets.cfg. Version comes from game/autoload/app.gd so it is defined once. No secrets are stored."""
import re,os
root=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); app=open(root+'/game/autoload/app.gd').read()
ver=re.search(r'VERSION := "([\d.]+)"',app).group(1); code=int(re.search(r'VERSION_CODE := (\d+)',app).group(1))
out=[]; n=0
class RAW(str): pass
def val(v): return str(v) if isinstance(v,RAW) else ('true' if v else 'false') if isinstance(v,bool) else str(v) if isinstance(v,(int,float)) else '"%s"'%v
def preset(name,plat,path,opts,feat=''):
    global n
    out.append(f'''[preset.{n}]

name="{name}"
platform="{plat}"
runnable=true
dedicated_server=false
custom_features="{feat}"
export_filter="all_resources"
include_filter="*.json"
exclude_filter="tests/*"
export_path="{path}"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.{n}.options]
'''); out.extend(f'{k}={val(v)}' for k,v in opts.items()); out.append(''); n+=1
def android(name,path,x86,v7,compress,store=False):
    preset(name,'Android',path,{'custom_template/debug':'../build/templates/android_debug.apk','custom_template/release':'../build/templates/android_release.apk','gradle_build/use_gradle_build':False,'gradle_build/compress_native_libraries':compress,'gradle_build/export_format':0,
     'architectures/armeabi-v7a':v7,'architectures/arm64-v8a':True,'architectures/x86':False,'architectures/x86_64':x86,
     'version/code':code,'version/name':ver,'package/unique_name':'com.stickmanmayhem.game','package/name':'Stickman Mayhem','package/signed':True,'package/app_category':2,'package/retain_data_on_uninstall':False,'package/exclude_from_recents':False,'package/show_in_android_tv':False,'package/show_in_app_library':True,'package/show_as_launcher_app':False,
     'launcher_icons/main_192x192':'res://assets/icons/icon_192.png','launcher_icons/adaptive_foreground_432x432':'res://assets/icons/adaptive_fg.png','launcher_icons/adaptive_monochrome_432x432':'res://assets/icons/adaptive_mono.png','launcher_icons/adaptive_background_432x432':'res://assets/icons/adaptive_bg.png',
     'graphics/opengl_debug':False,'screen/background_color':RAW('Color(0.043, 0.047, 0.071, 1)'),'screen/immersive_mode':True,'screen/support_small':True,'screen/support_normal':True,'screen/support_large':True,'screen/support_xlarge':True,
     'user_data_backup/allow':True,'permissions/internet':True,'permissions/access_network_state':True,'permissions/vibrate':True,
     # the download version updates itself; app stores do that themselves and do not allow this permission
     'permissions/custom_permissions':RAW('PackedStringArray()' if store else 'PackedStringArray("android.permission.REQUEST_INSTALL_PACKAGES")')},'store' if store else '')
android('Android','../build/android/StickmanMayhem.apk',False,False,False)
android('Android Debug','../build/android/StickmanMayhem-debug.apk',True,False,False)
android('Android Bundle','../build/android/base.apk',True,True,False,True)
preset('Web','Web','../build/web/index.html',{'variant/extensions_support':False,'variant/thread_support':False,'vram_texture_compression/for_desktop':True,'vram_texture_compression/for_mobile':False,'html/export_icon':True,'html/custom_html_shell':'','html/head_include':"<script>window.SM_API=location.origin;try{var x=new XMLHttpRequest();x.open('GET','../data/site.json',false);x.send();SM_API=JSON.parse(x.responseText).api||SM_API}catch(e){}</script><meta name='robots' content='noindex'><script>window.addEventListener('sm-ready',()=>parent!==window&&parent.postMessage('sm-ready',location.origin))</script>",'html/canvas_resize_policy':2,'html/focus_canvas_on_start':True,'html/experimental_virtual_keyboard':True,'progressive_web_app/enabled':False})
desk={'binary_format/embed_pck':True,'texture_format/s3tc_bptc':True,'texture_format/etc2_astc':False,'binary_format/architecture':'x86_64'}
preset('Windows','Windows Desktop','../build/windows/StickmanMayhem.exe',{**desk,'codesign/enable':False,'application/modify_resources':True,'application/icon':'res://assets/icons/icon.png','application/file_version':ver+'.0','application/product_version':ver+'.0','application/product_name':'Stickman Mayhem','application/file_description':'Stickman Mayhem'})
preset('Linux','Linux','../build/linux/StickmanMayhem.x86_64',desk)
open(root+'/game/export_presets.cfg','w').write('\n'.join(out)); print(ver,code)
