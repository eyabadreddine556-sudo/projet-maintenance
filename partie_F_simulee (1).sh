#!/bin/bash
# =====================================================
#  PARTIE F - Sauvegarde sur un 2e disque (SANS machine virtuelle)
#  Le "disque secondaire" est un fichier de 200 Mo (disque virtuel).
#  Prerequis : avoir lance avant  sudo bash projet_clair.sh
#  Lancer avec : sudo bash partie_F_simulee.sh
# =====================================================

V='\033[32m'; R='\033[31m'; J='\033[33m'; N='\033[0m'
OK=0; KO=0
IMG=/root/disque_secondaire.img
verif() { if [ "$2" = "$3" ]; then echo -e "  ${V}[OK]${N}      $1"; OK=$((OK+1)); else echo -e "  ${R}[ERREUR]${N}  $1 (attendu: $3 / obtenu: $2)"; KO=$((KO+1)); fi; }
etape() { echo; echo -e "${J}--- $1 ---${N}"; }

[ "$EUID" -eq 0 ] || { echo "Lancez avec sudo : sudo bash $0"; exit 1; }
[ -d /Maintenance ] || { echo "Dossier /Maintenance absent : lancez d'abord  sudo bash projet_clair.sh"; exit 1; }

echo -e "${J}==============================================${N}"
echo -e "${J}  F. SAUVEGARDE SUR LE DISQUE SECONDAIRE${N}"
echo -e "${J}==============================================${N}"

# 21. Ajouter un 2e disque virtuel (ici : un fichier de 200 Mo)
etape "21. Ajout d'un 2e disque virtuel (200 Mo)"
umount /mnt/Sauvegarde 2> /dev/null
rm -f $IMG
truncate -s 200M $IMG
DISK=$(losetup -fP --show $IMG)
echo "  Disque virtuel cree : $DISK"

# 22. Identifier le disque
etape "22. Identification du disque (lsblk)"
lsblk $DISK

# 23. Partition + systeme de fichiers ext4
etape "23. Partition et formatage ext4"
echo ',,L' | sfdisk $DISK > /dev/null 2>&1
# la partition commence au secteur 2048 (= 1 048 576 octets)
PART=$(losetup -o 1048576 -f --show $IMG)
mkfs.ext4 -q -F $PART
echo "  Partition creee : $PART (ext4)"
verif "systeme de fichiers de la partition" "$(blkid -o value -s TYPE $PART)" ext4

# 24. Point de montage Sauvegarde
etape "24. Point de montage /mnt/Sauvegarde"
mkdir -p /mnt/Sauvegarde
verif "point de montage cree" "$([ -d /mnt/Sauvegarde ] && echo oui || echo non)" oui

# 25. Monter et copier l'arborescence Maintenance
etape "25. Montage et copie de /Maintenance"
mount $PART /mnt/Sauvegarde
verif "disque monte sur /mnt/Sauvegarde" "$(mountpoint -q /mnt/Sauvegarde && echo oui || echo non)" oui
cp -a /Maintenance /mnt/Sauvegarde/
df -h /mnt/Sauvegarde | sed 's/^/  /'

# 26. Verifier la presence des fichiers sauvegardes
etape "26. Verification de la sauvegarde"
ls -R /mnt/Sauvegarde/Maintenance | sed 's/^/  /'
echo
verif "sauvegarde identique a l'original (diff -r)" "$(diff -r /Maintenance /mnt/Sauvegarde/Maintenance > /dev/null && echo oui || echo non)" oui
verif "droits conserves (Archives)" "$(stat -c %a /mnt/Sauvegarde/Maintenance/Archives)" 750
verif "proprietaire conserve (Archives)" "$(stat -c %U:%G /mnt/Sauvegarde/Maintenance/Archives)" chef1:ingenieurs

# 27. Demonter proprement
etape "27. Demontage du disque (umount)"
umount /mnt/Sauvegarde
verif "disque demonte" "$(mountpoint -q /mnt/Sauvegarde && echo non || echo oui)" oui
losetup -d $PART; losetup -d $DISK
lsblk | grep -c "Sauvegarde" > /dev/null && echo "  (point de montage encore visible)" || echo "  Plus aucun point de montage Sauvegarde dans lsblk"

echo
echo -e "${J}==============================================${N}"
echo -e "${J}  RESULTAT FINAL${N}"
echo -e "${J}==============================================${N}"
T=$((OK+KO))
if [ $KO -eq 0 ]; then echo -e "  ${V}$OK / $T tests reussis : PARTIE F CORRECTE${N}"; else echo -e "  ${R}$OK / $T reussis, $KO erreur(s)${N}"; fi
