;+
; Project     : VSO
;
; Name        : FILE_ZUNZIP
;
; Purpose     : Uncompress .Z compressed file 
;
; Category    : utility system
;
; Inputs      : FILE = file to decompress
;
; Outputs     : None
;
; Keywords    : OUT_DIR = Output directory for decompressed file [def is FILE directory]
;               LOCAL_FILE = Name of decompressed FILE
;               ERR = error message
;
; History     : 25-Jun-2026, Zarro (Retired) - written
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

pro file_zunzip,file,out_dir=out_dir,local_file=local_file,err=err,_ref_extra=extra,verbose=verbose

err=''
local_file=''
verbose=keyword_set(verbose)
windows=os_family(/lower) eq 'windows'

;-- input checks

if ~valid_file(file,err=err) then return

dfile=full_path(file)
chk=stregex(dfile,'\.Z$',/bool) 
if ~chk then begin
 err='Input file is not Z-compressed.
 mprint,err,_extra=extra
 return
endif
 
if is_string(out_dir) then dpath=full_path(out_dir) else dpath=file_dirname(dfile)
if ~valid_dir(dpath,err=err,/create) then return

error=0
catch, error
if (error ne 0) then begin
 catch, /cancel
 err=err_state()
 mprint,err,_extra=extra
 message,/reset
 return
endif

if windows then begin
 zfile=win_7zexe(err=err,_extra=extra)
 if is_string(err) then return
 cmd=zfile+' x -y -tZ -o'+'"'+dpath+'"'+' '+'"'+dfile+'"'
endif else begin
 dname=file_basename(dfile)
 tfile=concat_dir(dpath,dname)
 if dpath ne file_dirname(dfile) then file_copy,dfile,tfile,/allow_same,/overwrite
 rfile='"'+tfile+'"'
 cmd='uncompress -f '+rfile
endelse

espawn,cmd,/noshell,output,err=err,_extra=extra
if verbose then begin
 mprint,cmd,_extra=extra
 if is_string(output) then mprint,output,_extra=extra
endif

if is_string(err) then begin
 mprint,err,_extra=extra
 return
endif

ofile=str_repv(file_basename(dfile),'.Z','')
local_file=concat_dir(dpath,ofile)

if ~file_test(local_file,/reg) then begin
 err='Failed to decompress file.'
 mprint,err,_extra=extra
 local_file=''
endif

return & end
