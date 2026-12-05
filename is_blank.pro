;+
; Project     : HESSI
;                  
; Name        : IS_BLANK
;               
; Purpose     : return true if input is blank string
;                             
; Category    : string utility
;               
; Syntax      : IDL> a=is_blank(input)
;    
; Inputs      : INPUT= input string to check
;                              
; Outputs     : 1/0 if blank/nonblank
;                            
; History     : 15-Aug-2000, Zarro (EIT/GSFC) 
;                - written
;               28-Nov-2026, Zarro (Retired/Consultant)
;                - added _EXTRA
;
; Contact     : dzarro@solar.stanford.edu
;-    


function is_blank,input,_ref_extra=extra

return,~is_string(input,_extra=extra) 

end
