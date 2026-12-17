;+
; Project     : VSO
;
; Name        : SOCK_SEARCH
;
; Purpose     : Search for files or directories at a URL 
;
; Category    : utility system sockets
;
; Syntax      : IDL> sock_search,url,results
;
; Inputs      : URL = remote URL directory to search
;
; Outputs     : RESULTS = remote file or directory names
;
; Keywords    : ERR = error string
;               COUNT = # of results
;               DIRECTORY = search for directories
;               DATES = file/directory timestamps
;               LISTING = file listing on server
;               CLEAR_CACHE = clear caches
;
; History     : 20-Dec-2018, Zarro (ADNET)
;               21-Mar-2019, Zarro (ADNET)
;               - added DATES
;               4-October-2019, Zarro (ADNET)
;               - improved error propagation via keyword inheritance
;               24-Jan-2021, Zarro (ADNET)
;               - fixed bug with returned LISTING
;               22-May-2022, Zarro (ADNET)
;               - replace TRIM by faster TRIM2
;               15-December-2026, Zarro (Consultant/Retired)
;               - incorporated HASH for faster caching
;-

pro sock_search,url,results,_ref_extra=extra,err=err,count=count,directory=directory,dates=dates,$
                listing=listing,clear_cache=clear_cache,cache=cache

results='' & count=0 & dates='' & listing='' & status=0b
err=''

directory=keyword_set(directory)

common sock_search,dhash,fhash

if keyword_set(clear_cache) then begin
 if is_hash(dhash) then obj_destroy,dhash
 if is_hash(fhash) then obj_destroy,fhash
 status=1
 return
endif

;-- check caches

if keyword_set(cache) then begin

 if ~is_hash(dhash) then dhash=hash()
 if ~is_hash(fhash) then fhash=hash()

 if directory then update_hash,dhash,url,results,err=err,status=status,/get else $
  update_hash,fhash,url,results,err=err,status=status,/get

 if status then begin
  count=n_elements(results)
  if count ne 0 then begin
 ;  mprint,'Restoring from cache',_extra=extra
   if results[0] eq '' then count=0
   if (n_params() eq 1) then print,results
   return
  endif
 endif
endif

;-- parse out file or directory names

sock_list,url,listing,_extra=extra,err=err,location=location,cache=cache
if is_string(err) then return

out=listing
spec='[^\/\?\:\=\;\,\\]+'
delim=''
if directory then delim='\/'
sdate='> *([0-9]{4}-[0-9]{2}-[0-9]{2} *[0-9]{2}:[0-9]{2}) *<'
chk1=stregex(out,'<a href="('+spec+')'+delim+'">'+spec+delim+'</a>.+'+sdate+'.+',/ext,/sub)
;chk1=trim2(chk1)
names=trim2(comdim2(chk1[1,*]))
dates=trim2(comdim2(chk1[2,*])) 
chk2=where(names ne '' and dates ne '',count)
if count gt 0 then begin
 out=out[chk2]
 if is_string(location) then durl=location else durl=url
 if stregex(durl,'/$',/bool) then alim='' else alim='/'
 anames=names[chk2]
 if ~directory then anames=ascii_decode(anames)
 results=durl+alim+anames
 dates=dates[chk2]
endif else begin
 results=''
 dates=''
endelse

if count eq 1 then begin
 results=results[0] & dates=dates[0] 
endif
if results[0] eq '' then count=0

if directory then update_hash,dhash,url,results,err=err,status=status else $
 update_hash,fhash,url,results,err=err,status=status
 
if (n_params() eq 1) then print,results
return & end
