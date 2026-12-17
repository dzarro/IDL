;+
; Project     : VSO
;
; Name        : UPDATE_HASH
;
; Purpose     : Update KEY/VALUE pair in a HASH object. 
;               If KEY is not present, KEY/VALUE will be added.
;               If KEY is present, old VALUE will be deleted and
;               replaced with new.
;
; Category    : objects, utility
;
; Syntax      : IDL> update_hash,hash,key,value
;
; Inputs      : HASH = HASH object
;               KEY = key name
;               VALUE = key value
;
; Outputs     : None
;
; Keywords    : GET = return VALUE associated with KEY
;               DELETE = delete KEY and associated value
;               ERR = error message
;               NO_COPY = do not copy value when adding/extracting
;               STATUS = 1/0 for success/failure
;
; History     : 25-November-2020, Zarro (ADNET) - written
;               14-May-2022, Zarro (ADNET) - added /NO_COPY
;               15-Dec-2026, Zarro (Consultant/Retired) - added STATUS, improved input error checking
;
; Contact     : dzarro@solar.stanford.edu
;-

pro update_hash,hash,key,value,get=get,delete=delete,err=err,no_copy=no_copy,status=status,_extra=extra
err=''
status=0b

no_copy=keyword_set(no_copy)
get=keyword_set(get)
delete=keyword_set(delete)

if ~is_hash(hash) then begin
 err='First input parameter is not a HASH object.'
 mprint,err,_extra=extra
 return 
endif

if n_elements(key) ne 1 then begin
 err='HASH key must be scalar.
 mprint,err,_extra=extra
 return 
endif

if ~get && ~delete then begin
 if n_elements(value) eq 0 then begin
  err='HASH value is undefined.
  mprint,err,_extra=extra
  return
 endif
endif

error=0
catch,error
if (error ne 0) then begin
 err=err_state()
 catch,/cancel
 message,/reset
 mprint,err,_extra=extra
 return
endif

;-- if key doesn't exist, add key/value

chk=hash->haskey(key)
if (chk eq 0) && ~get && ~delete then begin
 if no_copy then hash[key]=temporary(value) else hash[key]=value
 status=1b
 return
endif

;-- return value if /get

if get then begin
 if chk eq 0 then begin
  value=null() 
  return
 endif
 if no_copy then value=hash->remove(key) else value=hash[key]
 status=1b
 return
endif

;-- delete key if /delete
 
if delete then begin
 if chk ne 0 then hash->remove,key 
 status=1b
 return
endif

;-- otherwise replace value 

if no_copy then hash[key]=temporary(value) else hash[key]=value

status=1b
return
end
