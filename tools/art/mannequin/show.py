from build import *
looks=[dict(hair='hair',top='top_tunic',bottom='bottom_trousers',shoes='shoes_boots'),
 dict(hair='hair',top='top_plate',bottom='bottom_trousers',shoes='shoes_greaves'),
 dict(hair='hair',hat='hat_wizard',top='top_tunic',bottom='bottom_trousers',shoes='shoes_greaves'),
 dict(hair='hair',hat='hat_wizard',top='top_plate',bottom='bottom_trousers',shoes='shoes_boots')]
Z=2; W=Image.new('RGB',(12*80*Z,len(looks)*140*Z),(92,66,52))
for r,l in enumerate(looks):
    for k in range(12):
        im=Image.fromarray(dress(k,**l)).crop((12,4,92,144)).resize((80*Z,140*Z),0); W.paste(im,(k*80*Z,r*140*Z),im)
W.save('mix.png')
