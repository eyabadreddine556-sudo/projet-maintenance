#!/bin/bash
# =====================================================
#  PARTIE F - Sauvegarde sur un disque secondaire (sans VM)
#  Le 2e disque est un fichier de 200 Mo (disque virtuel).
#  Prerequis : sudo bash projet_clair.sh   (cree /Maintenance)
#  Lancer    : sudo bash partie_F_claire.sh
# =====================================================

IMG=/root/disque_secondaire.img
MNT=/mnt/Sauvegarde
LOG=/tmp/partieF.log
V='\033[32m'; R='\033[31m'; J='\033[33m'; G='\033[90m'; B='\033[1m'; N='\033[0m'
RESUME=()

# ---------- fonctions d'affichage ----------
etape()  { echo; echo -e "${B}${J}ETAPE $1 : $2${N}"; }
cmd()    { echo -e "   ${G}commande :${N} $1"; }
ok()     { echo -e "   ${V}[OK]${N} $1"; }
info()   { echo -e "   $1"; }
succes() { RESUME+=("$1|$2|OK"); }
echec()  {
  echo -e "   ${R}[ERREUR]${N} $1"
  echo -e "   ${G}detail :${N} $(tail -1 $LOG 2>/dev/null)"
  RESUME+=("$2|$3|ERREUR")
  fin; exit 1
}

fin() {
  echo; echo -e "${B}${J}=========== RESUME DE LA PARTIE F ===========${N}"
  printf "  %-7s %-42s %s\n" "Etape" "Action" "Resultat"
  echo "  ------------------------------------------------------------"
  local nb_ok=0 nb_total=0 e a r
  for l in "${RESUME[@]}"; do
    IFS='|' read -r e a r <<< "$l"
    nb_total=$((nb_total+1))
    if [ "$r" = "OK" ]; then printf "  %-7s %-42s ${V}%s${N}\n" "$e" "$a" "OK"; nb_ok=$((nb_ok+1))
    else printf "  %-7s %-42s ${R}%s${N}\n" "$e" "$a" "ERREUR"; fi
  done
  echo "  ------------------------------------------------------------"
  if [ $nb_ok -eq 7 ] && [ $nb_total -eq 7 ]; then
    echo -e "  ${V}${B}PARTIE F REUSSIE : 7 etapes sur 7${N}"
  else
    echo -e "  ${R}${B}$nb_ok etape(s) reussie(s) sur 7${N}"
  fi
  echo
}

[ "$EUID" -eq 0 ] || { echo "Lancez avec sudo : sudo bash $0"; exit 1; }
[ -d /Maintenance ] || { echo "Le dossier /Maintenance n'existe pas. Lancez d'abord : sudo bash projet_clair.sh"; exit 1; }

echo -e "${B}${J}=====================================================${N}"
echo -e "${B}${J}   PARTIE F : SAUVEGARDE SUR UN DISQUE SECONDAIRE${N}"
echo -e "${B}${J}=====================================================${N}"

# nettoyage d'un ancien essai
umount $MNT 2> /dev/null
losetup -D 2> /dev/null
rm -f $IMG

# ---------- 21. Ajouter un 2e disque ----------
etape 21 "Ajouter un deuxieme disque virtuel"
cmd "truncate -s 200M $IMG"
truncate -s 200M $IMG > $LOG 2>&1 || echec "Creation du disque impossible" 21 "Ajout du 2e disque"
ok "Disque virtuel de 200 Mo cree"
succes 21 "Ajout du 2e disque virtuel (200 Mo)"

# ---------- 22. Identifier le disque et sa partition ----------
etape 22 "Identifier le disque et sa partition"
cmd "sfdisk (creer la partition)  puis  fdisk -l (afficher)"
echo ',,L' | sfdisk $IMG > $LOG 2>&1 || echec "Creation de la partition impossible" 22 "Identification disque + partition"
fdisk -l $IMG 2> /dev/null | grep -E "^Disk /|^Device|^$IMG" | sed 's/^/     /'
ok "Disque : $IMG   |   Partition 1 : Linux, 199 Mo"
succes 22 "Identification du disque et de la partition"

# ---------- 23. Preparer le systeme de fichiers ----------
etape 23 "Preparer le systeme de fichiers (formatage ext4)"
cmd "losetup (relier le disque)  puis  mkfs.ext4 (formater)"
PART=$(losetup -o 1048576 -f --show $IMG 2> $LOG)
[ -n "$PART" ] || echec "Le disque virtuel n'a pas pu etre relie" 23 "Formatage ext4 de la partition"
mkfs.ext4 -q -F $PART > $LOG 2>&1 || echec "Formatage impossible" 23 "Formatage ext4 de la partition"
TYPE=$(blkid -o value -s TYPE $PART)
if [ "$TYPE" = "ext4" ]; then ok "Partition $PART formatee en ext4"; succes 23 "Formatage de la partition en ext4"
else echec "Type obtenu : $TYPE (attendu : ext4)" 23 "Formatage ext4 de la partition"; fi

# ---------- 24. Point de montage ----------
etape 24 "Creer le point de montage Sauvegarde"
cmd "mkdir -p $MNT"
mkdir -p $MNT > $LOG 2>&1 || echec "Creation impossible" 24 "Point de montage"
ok "Dossier $MNT cree"
succes 24 "Creation du point de montage Sauvegarde"

# ---------- 25. Monter et copier ----------
etape 25 "Monter le disque et copier Maintenance"
cmd "mount $PART $MNT"
mount $PART $MNT > $LOG 2>&1
if ! mountpoint -q $MNT; then echec "Le disque n'est pas monte (copie annulee)" 25 "Montage et copie de Maintenance"; fi
ok "Disque monte sur $MNT"
cmd "cp -a /Maintenance $MNT/"
cp -a /Maintenance $MNT/ > $LOG 2>&1 || echec "Copie impossible" 25 "Montage et copie de Maintenance"
ok "Dossier Maintenance copie sur le disque secondaire"
df -h $MNT | tail -1 | awk '{printf "   Espace du disque : taille %s, utilise %s (%s)\n", $2, $3, $5}'
succes 25 "Montage du disque et copie de Maintenance"

# ---------- 26. Verifier la sauvegarde ----------
etape 26 "Verifier la presence des fichiers sauvegardes"
cmd "ls -R $MNT/Maintenance   et   diff -r"
echo "   Contenu de la sauvegarde :"
(cd $MNT && find Maintenance | sort | sed -e 's|[^/]*/|   |g' -e 's|^|     |') | grep -v '^ *$'
if diff -r /Maintenance $MNT/Maintenance > $LOG 2>&1; then ok "La sauvegarde est identique a l'original"
else echec "La sauvegarde est differente de l'original" 26 "Verification de la sauvegarde"; fi
DROITS=$(stat -c %a $MNT/Maintenance/Archives)
[ "$DROITS" = "750" ] && ok "Les droits sont conserves (Archives = 750)" || echec "Droits differents ($DROITS)" 26 "Verification de la sauvegarde"
succes 26 "Verification des fichiers sauvegardes"

# ---------- 27. Demonter ----------
etape 27 "Demonter le peripherique proprement"
cmd "umount $MNT"
umount $MNT > $LOG 2>&1
if mountpoint -q $MNT; then echec "Le disque est toujours monte" 27 "Demontage du disque"; fi
losetup -d $PART 2> /dev/null
ok "Disque demonte : on peut le retirer sans risque"
succes 27 "Demontage propre du disque"

fin
