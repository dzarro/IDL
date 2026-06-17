;+
; Project     : SDO
;
; Name        : IRS__DEFINE
;
; Purpose     : Class definition for IRIS object
;
; Category    : Objects
;
; History     : 8-Mar-2017, Zarro (ADNET) - written
;               9-Jan-2019, Zarro (ADNET) - made WCS default
;               13-Jun-2026, Zarro (Retired) - replaced VSO by OSDC for remote data source
;
; Contact     : dzarro@solar.stanford.edu
;-
;---------------------------------------------------

function iris::init,_ref_extra=extra

if ~self->fits::init(_extra=extra) then return,0

self->setenv,_extra=extra

v=self->have_path(_extra=extra,err=err)

self.osdc=obj_new('osdc')

return,1

end

;---------------------------------------------------

function iris::search,tstart,tend,_ref_extra=extra,count=count,times=times

count=0L
dstart=get_def_times(tstart,tend,dend=dend,_extra=extra,/vms)

o=self.osdc
o->condition,'INSTRUME: ,IRIS/SJI'
o->condition,'EPOCH_START: '+dstart                               
o->condition,'EPOCH_END: '+dend
o->condition,'STATUS: ,Level 2'
o->condition,'Gx: NONE'
o->search,out

if ~is_struct(out) then return,''
count=n_elements(out)

server='https://sdc.uio.no/vol/fits/iris/level2'
datepath=out.datepath
subpath=out.subpath
hourpath=out.hourpath
file=out.file+'.fits.gz'
path=datepath+'/'+subpath+'/'+hourpath+'/'+file
path=str_repv(path,'//','/')
files=server+'/'+path

times=parse_time(hourpath,/tai)

return,files

end

;----------------------------------------------------------------
pro iris::read,file,index,data,_ref_extra=extra,err=err,roll_correct=roll_correct,$
                    no_prep=no_prep,count=count

err=''
delvarx,index,data
self->getfile,file,local_file=rfile,err=err,_extra=extra,count=count
if (count eq 0) then return

do_prep=~keyword_set(no_prep)
self->empty
have_iris_path=self->have_path(_extra=extra)

k=0
for i=0,count-1 do begin
 err='' & dfile=rfile[i]

 if ~self->is_valid(dfile,prepped=prepped,err=err) then begin
  mprint,err
  continue
 endif

;-- read file

 if ~have_iris_path then mreadfits,dfile,index,data,_extra=extra else begin
  if prepped then reader='read_iris_l2' else reader='read_iris'
  call_procedure,reader,dfile,index,data,/noshell,/use_shared,/uncomp_delete,_extra=extra
 endelse

 if ~is_struct(index) then begin
  err='Error reading - '+dfile
  mprint,err,_extra=extra
  continue
 endif

;-- prep file

 if do_prep && ~prepped then begin
  if have_iris_path then begin
   iris_prep,index,data,pindex,pdata
   if is_struct(pindex) then begin
    index=pindex & data=temporary(pdata)
   endif else begin 
    err='Error prepping - '+dfile
    continue
   endelse
  endif else begin
   if i eq 0 then mprint,'Skipping prepping.'
  endelse
 endif

;-- make maps

desc='IRIS'
if have_tag(index,'obs_desc') then desc=index.obs_desc
if have_tag(index,'crs_desc') then desc=index.crs_desc

 nimg=n_elements(index)
 sel=indgen(nimg)
 if nimg gt 1 then begin
  id=desc
  sel=xsel_list_multi(id,cancel=cancel,/index,/all)
  if cancel then continue
 endif
 
 nimg=n_elements(sel)
 for j=0,nimg-1 do begin
  jj=sel[j]
  self->mk_map,index[jj],data[*,*,jj],k,_extra=extra,filename=dfile,id='IMG# '+trim2(jj)+' '+desc[jj],/wcs
  self->set,k,grid=30,/limb,/log
  self->colors,k
  k=k+1
 endfor

endfor

count=self->get(/count)
if count eq 0 then begin 
 err='No maps created.'
 mprint,err,_extra=extra
 return
endif else mprint,trim(count)+' maps created.'

if keyword_set(roll_correct) then self->roll_correct

return & end

;-----------------------------------------------------------------------

function iris::is_prepped,index
 
prepped=0b
if ~is_struct(index) then return,0b
if ~have_tag(index,'history') then return,0b
chk=where(stregex(index.history,'iris_prep',/bool),count)
prepped=count gt 0

return,prepped
end

;------------------------------------------------------------------------

function iris::is_valid,file,prepped=prepped,err=err
err=''
prepped=0b
;if is_blank(file) then return,0b
n_ext=get_fits_extn(file,err=err)
if (n_ext eq 0) || is_string(err) then return,0b

for i=0,n_ext-1 do begin
 header='' & valid=0b & err=''
 mrd_head,file,header,err=err,ext=i
 if is_string(err) then continue
 if is_string(header) then begin
  s=fitshead2struct(header)
;  if have_tag(s,'origin') then if stregex(s.origin,'IRIS',/bool,/fold) then valid=1b
  if have_tag(s,'telescop') then if stregex(s.telescop,'IRIS',/bool,/fold) then valid=1b
  if valid then begin
   prepped=self->is_prepped(s)
   return,valid
  endif
 endif
endfor
err='Invalid IRIS file.'

return,0b
end

;-----------------------------------------------------------------------------
;-- check for IRIS and SDO branches in !path

function iris::have_path,err=err,verbose=verbose,_extra=extra

err='' & ok=1b

if ~have_proc('read_iris') || ~have_proc('read_iris_l2') || ~have_proc('iris_prep') then begin
 ssw_path,/iris,/quiet
 if ~have_proc('read_iris') || ~have_proc('read_iris_l2') || ~have_proc('iris_prep') then begin
  err='IRIS branch of SSW not installed.'
 endif
endif

if ~have_proc('read_sdo') then begin
 ssw_path,/ontology,/quiet
 if ~have_proc('read_sdo') then begin
  if is_string(err) then err=err+' & '+'VOBS/Ontology branch of SSW not installed.'
 endif
endif

if is_string(err) then begin
 if verbose then mprint,err,_extra=extra
 ok=0b
endif
 
return,ok
end

;------------------------------------------------------------------------
;-- setup IRIS environment variables

pro iris::setenv,_extra=extra

if is_string(chklog('IRIS_RESPONSE')) then return
mklog,'$SSW_IRIS','$SSW/iris',/local

idl_startup=local_name('$SSW/iris/setup/IDL_STARTUP')
if file_test(idl_startup,/reg) then main_execute,idl_startup

file_env=local_name('$SSW/iris/setup/setup.iris_env')
file_setenv,file_env,_extra=extra

return & end

;------------------------------------------------------------------------------
;-- load IRIS color table

pro iris::colors,k

if ~have_proc('iris_lct') then return
index=self->get(k,/index)
if ~is_struct(index) then return
iris_lct,index,red,green,blue,/noload
self->set,k,red=red,green=green,blue=blue,/has_colors

return & end

;-----------------------------------------------------------------------
;-- cleanup object

pro iris::cleanup

obj_destroy,self.osdc

if have_method('fits','cleanup') then self->fits::cleanup

return & end

;------------------------------------------------------
pro iris__define,void                 

void={iris, osdc:obj_new(), inherits fits,inherits prep}

return & end
