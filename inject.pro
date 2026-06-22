;+
; Project     : SDAC
;                  
; Name        : INJECT
;               
; Purpose     : Inject code into a program
;                             
; Category    : system utility 
;               
; Syntax      : IDL> inject,code,program,line
;
; Inputs:     : CODE = string array with source code to inject
;               PROGRAM = name of program file to inject
;      
; Outputs     : None
;
; Keywords    : LINE = line number in program where to inject
;               VERBOSE = set for verbose output
;               ERR = error string
;               SOURCE = if set, input program is in code format
;                          
; History     : 8-Jun-2026, Zarro (Retired) - written
;               
; Contact     : dzarro@solar.stanford.edu
;-    

pro inject,code,program,line=line,err=err,_extra=extra,source=source

;-- error checks

if is_blank(program) then begin
 err='Input program source must be non-blank string.'
 mprint,err,_extra=extra
 return
endif

if is_blank(code) then begin
 err='Injected code must be non-blank string.'
 mprint,err,_extra=extra
 return
endif

if ~is_number(line) then begin
 err='Input line number must be numeric.'
 mprint,err,_extra=extra
 return
endif

if ~keyword_set(source) then begin
 chk=have_proc(program,out=pfile,err=err,/init)
; p=prog_type(program,prog_file=pfile,err=err,_extra=extra)
;if (p eq 0) || is_string(err) then return
 if is_string(err) then begin
  mprint,err,_extra=extra
  return
 endif
 lines=rd_ascii(pfile)
endif else lines=program
 
np=n_elements(lines)
if abs(line) ge np then begin
 err='Line number exceeds source size.'
 mprint,err,_extra=extra
 return
endif

if n_elements(code) eq 1 then begin
 scode='"'+code+'"'
 scode='s=execute('+scode+')'
endif else scode=code

;-- insert code and compile new source code

nlines=[lines[0:line-1],scode,lines[line:np-1]]
compile,nlines,err=err,_extra=extra

return & end