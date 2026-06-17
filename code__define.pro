
function code::init,program,_ref_extra=extra

self.source=ptr_new('',/all)
if is_string(program) then self->load,program,_extra=extra

return,1

end

;------------------------------------------------------
;--  compile program in memory

pro code::compile,_ref_extra=extra,err=err

err=''
source=self->getprop(/source)
compile,source,_extra=extra,err=err

return & end

;---------------------------------------------------------
;-- load program into memory

pro code::load,program,_ref_extra=extra

p=prog_type(program,_extra=extra,code=source)
if (p gt 0) && is_string(source) then *self.source=source

return & end

;---------------------------------------------------------
;-- inject code into program source

pro code::inject,code,err=err,_ref_extra=extra

source=self->getprop(/source)
inject,code,source,_extra=extra,/source

return & end

;--------------------------------------------------------
;-- replace string text in program with new text

pro code::replace,old,new,err=err,_ref_extra=extra

err=''
source=self->getprop(/source,err=err)
if is_blank(source) then begin
 err='No program loaded.'
 mprint,err,_extra=extra
 return
endif

if ~scalar_string(old) || ~scalar_string(new) then begin
 err='Old and new strings must be scalar non-blank values.
 mprint,err,_extra=extra
 return
endif

new_source=str_repv(source,old,new,/fold,count=count)

if count eq 0 then begin
 mprint,'Nothing to replace.',_extra=extra
 return
endif

compile,new_source,err=err,_extra=extra

return & end

;---------------------------------------------------------
pro code::cleanup

ptr_free,self.source
         
return
end
      
;------------------------------------------------------------

pro code__define                 

void={code, source:ptr_new(), inherits gen}

return & end
