;+
; Project     : VSO
;
; Name        : SOCK_GET
;
; Purpose     : Wrapper around IDLnetURL object to download
;               files via HTTP and FTP
;
; Category    : utility system sockets
;
; Syntax      : IDL> sock_get,url,out_name,out_dir=out_dir
;
; Inputs      : URL = remote URL file name to download
;               OUT_NAME = optional output name for downloaded file
;
; Outputs     : See keywords
;
; Keywords    : LOCAL_FILE = Full name of copied file
;               OUT_DIR = Output directory to download file
;               CLOBBER = Clobber existing file
;               STATUS = 0/1/2/3 fail/success/file exists/canceled
;               CANCELLED = 1 if download cancelled
;               PROGRESS = Show download progress
;               NO_CHECK = don't check remote server for valid URL.
;                          Use when sure that remote file is
;                          available
;               QUIET = turn off all messages [def = VERBOSE]
;               USE_LOCAL_TIME = timestamp downloaded file to local
;               time
;               BACKGROUND = download in background thread
;               TEMP_DIR = set to download to system TEMP directory
;               NO_DIR_CHECK = set to skip checking if OUT_DIR exist
;               and is writeable.
;               KEEP_NEWER = do not download if local file is newer than remote file
;               NO_UPDATE_TIME = do not update timestamp of locally downloaded file to that of remote counterpart
;
; History     : 27-Dec-2009, Zarro (ADNET) - written
;                8-Oct-2010, Zarro (ADNET) - dropped support for
;                COPY_FILE. Use LOCAL_FILE.
;               28-Sep-2011, Zarro (ADNET) - ensured that URL_SCHEME
;               property is set to that of input URL   
;               19-Dec-2011, Zarro (ADNET) 
;                - made http the default scheme
;               7-Sep-2012, Zarro (ADNET)
;                - added more stringent check for valid HTTP status code
;                  200
;               27-Sep-2012, Zarro (ADNET)
;                - added check for FTP status code
;               27-Dec-2012, Zarro (ADNET)
;                 - added /NO_CHECK
;               12-Mar-2012, Zarro (ADNET)
;                 - replaced SOCK_RESPONSE by SOCK_HEAD
;               25-May-2014, Zarro (ADNET)
;                 - vectorized
;                 - use FILE_MOVE,/OVERWRITE instead of FILE_DELETE
;               20-Oct-2014, Zarro (ADNET)
;                 - added more header error checking
;               3-Nov-2014, Zarro (ADNET)
;                 - relaxed some error checking
;               8-Nov-2014, Zarro (ADNET)
;                 - improved FTP support
;               18-Nov-2014, Zarro (ADNET)
;                 - added check for local vs remote timestamps
;                 - sped up progress bar by reducing plot updates
;               25-Nov-2014, Zarro (ADNET)
;                 - can now set PROGRESS to value between 1 and 100%
;                   (e.g. PROGRESS=20 to update every 20%)
;                 - check timestamp of remote file for newer version
;                   (requires making CHECK the default)
;               5-Feb-2015, Zarro (ADNET)
;                 - added additional checks for failed downloads
;               10-Feb-2015, Zarro (ADNET)
;               - pass input URL directly to IDLnetURL2 to parse
;                 PROXY keyword properties in one place
;               28-Nov-2015, Zarro (ADNET)
;               - check for blank file name in queries
;               4-Sep-2016, Zarro (ADNET)
;               - added check for DISPOSITION name
;               16-Sep-2016, Zarro (ADNET)
;               - added call to URL_FIX
;               30-Sep-2016, Zarro (ADNET)
;               - added QUIET and improved error checking
;               10-Oct-2016, Zarro (ADNET)
;               - added check for URL redirect
;               7-Nov-2016, Zarro (ADNET)
;               - return error message for invalid input URL
;               12-Nov-2016, Zarro (ADNET)
;               - fixed bug caused by blank file name in QUERY string
;               30-January-2017, Zarro (ADNET)
;               - added check for SSL support
;               10-March-2017, Zarro (ADNET)
;               - removed check for newer file for queries 
;               23-June-2017, Zarro (ADNET)
;               - force download for query URL's
;               5-Aug-2017, Zarro (ADNET)
;               - inhibit progress bar when running in Python-IDL bridge mode as it can
;                 crash the widget manager on some systems.
;               8-December-2017, Zarro (ADNET)
;               - added more error checking
;               3-January-2018, Zarro (ADNET)
;               - replace temp download file name with unique session ID to
;                 avoid collisions.
;               1-May-2018, Zarro (ADNET)
;               - removed duplicate call to FILE_CHMOD
;               28-May-2018, Zarro (ADNET)
;               - skip calling sock_check for FTP
;               11-Jan-2019, Zarro (ADNET)
;               - add /USE_LOCAL_TIME and made default to timestamp
;                 downloaded file with UTC
;               19-Jan-2019, Zarro (ADNET)
;               - download to temporary directory before moving
;                 to user-specified directory
;               26-Jan-2019, Zarro (ADNET) 
;               - more error checking and prevention
;               4-Feb-2019, Zarro (ADNET) 
;               - allowed special characters (: and .) in downloaded filenames
;               2-Mar-2019, Zarro (ADNET) 
;               - replaced FILE_TEST with FILE_SEARCH
;               5-Sep-2019, Zarro (ADNET)
;               - add /A_EXECUTE to ensure execute bit for program files
;               15-Nov-2019, Zarro (ADNET) 
;               - added more error checking
;               8-Jun-2020, Zarro (ADNET)
;               - added test for directory write access 
;               28-Aug-2020, Zarro (ADNET)
;               - output error messages regardless of /VERBOSE 
;               30-Nov-2020, Zarro (ADNET)
;               - improved error messaging
;               13-Jan-2021, Zarro (ADNET)
;               - fixed bug with /PROGRESS not working for QUERY URL's
;               3-Mar-2022, Zarro (ADNET)
;               - added /TEMP_DIR/user/local/solarsoft/gen/idl/http/applets/gmtclock.dat
;               11-May-2022, Zarro (ADNET)
;               - added /NO_DIR_CHECK
;               11-Jul-2025, Zarro (Retired)
;               - added check for gzip encoded remote file
;               11-Nov-2025, Zarro (Retired)
;                - added KEEP_NEWER
;               12-May-2026, Zarro (Retired)
;                 - added NO_UPDATE_TIME
;
; Contact     : dzarro@solar.stanford.edu
;-
;-----------------------------------------------------------------  
function sock_get_callback, status, progress, data  

if (progress[0] eq 1) && (progress[1] gt 0) then begin
 if ptr_valid(data) then begin
  (*data).completed=progress[1] eq progress[2]
  val = float(progress[2])/float(progress[1])
  pval=100.*val
  if ~(*data).completed && ~(*data).cancelled then begin
   if ~widget_valid( (*data).pid) then begin
    bsize=progress[1]
    bmess=trim(str_format(bsize,"(i10)"))
    cmess=['Please wait. Downloading...','File: '+(*data).file,$
           'Size: '+bmess+' bytes',$
           'From: '+(*data).server,$
           'To: '+(*data).ofile]
    (*data).pid=progmeter(/init,button='Cancel',_extra=extra,input=cmess)
   endif
  endif 
 
  if (pval ge (*data).bar) then begin
   if widget_valid((*data).pid) then begin
    if (progmeter((*data).pid,val) eq 'Cancel') then begin
     xkill,(*data).pid
     (*data).cancelled=1b
     return,0
    endif else (*data).bar=(*data).bar+(*data).init
   endif
  endif 
 endif
endif

if ~exist(bsize) then bsize=0l

if ptr_valid(data) then begin
 (*data).bsize=bsize
 if ((*data).completed || (*data).cancelled) then xkill,(*data).pid
endif
 
return, 1
end

;-----------------------------------------------------------------------------

pro sock_get_main,url,out_name,clobber=clobber,local_file=local_file,no_check=no_check,$
  progress=progress,err=err,status=status,cancelled=cancelled,$
  out_dir=out_dir,_ref_extra=extra,verbose=verbose,$
  use_local_time=use_local_time,temp_dir=temp_dir,$
  no_dir_check=no_dir_check,keep_newer=keep_newer,no_update_time=no_update_time      
                  
err='' & status=0
cancelled=0b
local_file=''
use_local_time=keyword_set(use_local_time)
verbose=keyword_set(verbose)
clobber=keyword_set(clobber)
keep_newer=keyword_set(keep_newer)
no_update_time=keyword_set(no_update_time)

if ~is_url(url,_extra=extra,/scalar,err=err,verbose=verbose) then return

error=0
catch,error
if (error ne 0) then begin
 err=err_state()
 mprint,err,_extra=extra
 catch, /cancel
 message,/reset
; return
 goto,bail  
endif
  
stc=url_parse(url)
file=file_basename(stc.path)
path=file_dirname(stc.path)+'/'
query=stc.query

if is_blank(file) then file=str_replace(stc.host,'.','_')

;-- default copying file with same name to current directory

if n_elements(out_name) gt 1 then begin
 err='Output filename must be scalar string.'
 mprint,err,_extra=extra
 return
endif

ofile=file & odir=curdir()
if is_string(out_name) then begin
 tname=local_name(out_name)
 tdir=file_dirname(tname)
 if is_string(tdir) && tdir ne '.' then odir=tdir
 tfile=file_basename(out_name) 
 if is_string(tfile) then ofile=tfile
endif

if keyword_set(temp_dir) then odir=get_temp_dir()
if is_string(out_dir) then odir=local_name(out_dir)
if ~keyword_set(no_dir_check) then begin
 if ~file_test(odir,/direct) then begin
  err='Non-existent directory - '+odir
  mprint,err,_extra=extra
  return
 endif
 ;if ~file_test(odir,/write) then begin
 ; err='No write access to directory - '+odir
 ; mprint,err,_extra=extra
 ; return
 ;endif
endif

;-- check write access to output file

ofile=concat_dir(odir,ofile)
oinfo=file_info(ofile)
have_file=oinfo.exists
;if have_file && ~file_test(ofile,/write) then begin
; err='No write access to file - '+ofile
; mprint,err,_extra=extra
; return
;endif
 
osize=0l & otime=0.
if have_file then begin
 osize=oinfo.size
 otime=file_time(ofile,/tai)
endif

bsize=0l & chunked=0b & ok=1b & rdate='' & code=404 & disposition=''
durl=url_fix(url,_extra=extra)

use_ftp=is_ftp(durl)
pre_check=~keyword_set(no_check) && is_blank(query) && ~use_ftp
if is_number(progress) then begin
 if (progress gt 0) && ~use_ftp then pre_check=1b
endif

if pre_check then begin
 chk=sock_check(durl,chunked=chunked,disposition=disposition,size=bsize,$
               _extra=extra,date=rdate,err=err,$
                location=location,verbose=verbose,used_browser=used_browser)
 if ~chk then begin
  if is_blank(err) then err='URL unavailable.'
  mprint,err,_extra=extra
  return
 endif		
 if is_string(location) then durl=location
 if is_string(disposition) then ofile=disposition
endif

;-- check if remote file is newer
;   (a URL query doesn't have a remote timestamp, so we don't check in
;   this case) 

newer_local_file=0b & time_change=1b & size_change=1b & newer_remote_file=1b
if valid_time(rdate) && have_file then begin
 ldate=file_time(ofile,/vms)
 flocal_time=anytim2tai(ldate)
 fremote_time=anytim2tai(rdate)
 if use_local_time then fremote_time=fremote_time+ut_diff(/sec) 
 dprint,'% Remote file time: ',anytim2utc(fremote_time,/vms)
 dprint,'% Local file time: ',anytim2utc(flocal_time,/vms)
 time_change=flocal_time ne fremote_time
 newer_local_file=flocal_time gt fremote_time
 newer_remote_file=fremote_time gt flocal_time
endif

;-- if file exists, download a new one if /CLOBBER or local size or time
;   differs from remote (unless KEEP_NEWER is set)

if newer_local_file && keyword_set(keep_newer) && ~clobber then begin
 if verbose then mprint,'Keeping newer local file',_extra=extra
 local_file=ofile
 status=4
 return
endif

if (bsize ge 0) && (osize ge 0) then size_change=(long(bsize) ne long(osize))
download=~have_file || clobber || size_change || time_change || is_string(query)
if ~download then begin
 if verbose then begin
  mprint,ofile+' exists (not downloaded). Use /clobber to re-download.',_extra=extra
 endif
 local_file=ofile
 status=2
 return
endif

;-- initialize object 

if verbose then mprint,'Downloading to: '+ofile,_extra=extra

ourl=obj_new('idlneturl2',durl,_extra=extra,browser=used_browser)

;-- show progress bar?

if is_number(progress) && ~is_pyidl() then begin
 if ~chunked && (bsize ne 0) && (progress gt 0.) then begin
  bar= 100. <  float(progress) > 10.
  if allow_windows() && (bar lt 100.) then begin
   callback_function='sock_get_callback'
   init=bar
   callback_data=ptr_new({file:file_basename(ofile),server:stc.host,ofile:ofile,pid:0l,bsize:bsize,init:init,$
    bar:bar,cancelled:0b,completed:0b})
   ourl->setproperty,callback_data=callback_data,callback_function=callback_function
  endif
 endif
endif

;-- download into temporary file and then rename to output file 

t_ofile=concat_dir(get_temp_dir(),file_basename(ofile)+'_'+session_id())
t1=systime(/seconds)
result = ourl->Get(file=t_ofile)  

bail:

if is_blank(t_ofile) then t_ofile=''

;-- check what happened

if obj_valid(ourl) then begin
 sock_message,ourl,disposition=disposition,date=rdate,size=bsize,encoding=encoding,_extra=extra,$
              code=code,verbose=verbose,err=err,type=type
endif

if ptr_valid(callback_data) then begin
 if (*callback_data).cancelled then begin
  err='Download cancelled.' 
  if verbose then mprint,err,_extra=extra
  cancelled=1b
  status=3
  return
  heap_free,callback_data
 endif
endif

if have_file && keep_newer && valid_time(rdate) && ~clobber then begin
 flocal_time=otime
 fremote_time=anytim2tai(rdate)
 if use_local_time then fremote_time=fremote_time+ut_diff(/sec) 
 time_change=flocal_time ne fremote_time
 newer_local_file=flocal_time gt fremote_time
 if newer_local_file then begin
  if verbose then mprint,'Keeping newer local file',_extra=extra
  local_file=ofile
  status=1
  return
 endif
endif
 
;-- check for likely failure possibilities

chk=file_info(t_ofile)
tsize=chk.size
scode=strmid(trim(code),0,1)
case 1 of
 scode ne '2': if is_blank(err) then err='Download failed.'
 ~chk.exists && (bsize eq 0l): begin
  status=1
  if verbose then mprint,'Remote file has zero byte size.',_extra=extra
  file_create,t_ofile,verbose=verbose
 end
 ~chk.exists && (bsize gt 0): err='File not written to disk (check write access).'
 chk.exists && (tsize eq 0) && (bsize gt 0): err='Downloaded file has zero byte size (check disk space).'
 (bsize gt 0) && (tsize gt 0) && (tsize ne bsize): err='File failed to download completely (possible network timeout).'
 is_blank(result): err='Download interrupted (try again).'
 ;is_string(derr): err=derr
 else: status=1
endcase

if (status eq 0) then begin
 if is_blank(err) then err='Download failed for unknown reasons.'
 if is_string(t_ofile) then file_delete,t_ofile,/quiet,/noexpand_path,/allow_nonexistent
 mprint,err,_extra=extra
 return
endif

;-- gunzip if encoded

if is_string(encoding) || is_string(type) then begin
 if (encoding eq 'gzip')  then begin
  g_ofile=t_ofile+'.gz'
  file_copy,t_ofile,g_ofile,/overwrite,/allow_same,/noexpand_path,/force
  file_gunzip,g_ofile,verbose=verbose,/delete
 endif
endif

;-- update downloaded filename to original name
 
if is_string(disposition) && is_blank(out_name) then begin
 bfile=file_basename(ofile)
 if disposition ne bfile then ofile=concat_dir(odir,disposition)
endif

;file_move,t_ofile,ofile,/overwrite,/allow_same,/noexpand_path

file_copy,t_ofile,ofile,/force,/allow_same,/overwrite,_extra=extra,/noexpand_path
file_delete2,t_ofile,/allow_nonexistent,_extra=extra,/noexpand_path
chmod,ofile,/g_read,/g_write,/u_read,/u_write,/noexpand_path,/a_execute,_extra=extra
local_file=ofile

;-- update timestamp of downloaded file
   
if valid_time(rdate) && ~no_update_time then begin
 ldate=rdate
 if use_local_time then ldate=anytim2utc(anytim2tai(rdate)+ut_diff(/sec),/vms)
 file_touch,ofile,ldate
endif

bsize=tsize
if verbose then begin
 t2=systime(/seconds)
 tdiff=t2-t1
 m1=trim(string(bsize,'(i10)'))+' bytes of '+file_basename(ofile)
 m2=' copied in '+strtrim(str_format(tdiff,'(f8.2)'),2)+' seconds.'
 mprint,m1+m2,_extra=extra
endif

status=1

return & end  

;-----------------------------------------------------------------------
  
pro sock_get,url,out_name,local_file=local_file,_ref_extra=extra,$
                     status=status,err=err,cancelled=cancelled,$
                     background=background

if keyword_set(background) then begin
 thread,'sock_get',url,out_name,local_file=local_file,_extra=extra,$
                     status=status,err=err,cancelled=cancelled
 return
endif

err='' & status=0 & cancelled=0b & local_file=''

np=n_elements(url)
if np eq 0 then begin
 mprint,'Undefined input URL.',_extra=extra
 return
endif

if is_string(out_name) then begin
 if (n_elements(out_name) ne np) then begin
  err='Number of elements of output file name and input URL must match.'
  mprint,err,_extra=extra
  return
 endif
endif else out_name=strarr(np)
local_file=strarr(np)
status=intarr(np)
cancelled=bytarr(np)

for i=0,np-1 do begin
 sock_get_main,url[i],out_name[i],local_file=lfile,err=err,status=lstatus,$
               cancelled=lcancelled,_extra=extra
 if is_string(err) || (lstatus eq 0) || lcancelled then continue
 local_file[i]=lfile
 status[i]=lstatus
 cancelled[i]=lcancelled
endfor

if np eq 1 then begin
 local_file=local_file[0]
 out_name=out_name[0]
 status=status[0]
 cancelled=cancelled[0]
endif

return & end
