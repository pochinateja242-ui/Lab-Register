export function laboratoryMaterials(user){if(['Administrator','Lab Head'].includes(user?.role))return ['Monolithic','Brick','Casting Flux'];const department=user?.department||user?.laboratory;return ['Monolithic','Brick','Casting Flux'].includes(department)?[department]:[];}
export function canAccessMaterial(user,material){return laboratoryMaterials(user).includes(material);}
