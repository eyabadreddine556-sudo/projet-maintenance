#!/bin/bash
# =====================================================
#  MINI-PROJET 2 - Maintenance biomedicale (resultats clairs)
# =====================================================
#  sudo bash projet_clair.sh            -> parties B a E + score final
#  sudo bash projet_clair.sh D          -> une seule partie (B, C, D, E, F)
#  sudo bash projet_clair.sh nettoyer   -> tout supprimer
# =====================================================

BASE=/Maintenance
DISK=/dev/sdb
OK=0; KO=0
V='\033[32m'; R='\033[31m'; J='\033[33m'; N='\033[0m'

titre() { echo; echo -e "${J}==============================================${N}"; echo -e "${J}  $1${N}"; echo -e "${J}==============================================${N}"; }

# verif "description" obtenu attendu
verif() {
  if [ "$2" = "$3" ]; then echo -e "  ${V}[OK]${N}      $1"; OK=$((OK+1))
  else echo -e "  ${R}[ERREUR]${N}  $1  (attendu: $3 / obtenu: $2)"; KO=$((KO+1)); fi
}

# ---------------- B. Groupes et utilisateurs ----------------
partie_B() {
  titre "B. UTILISATEURS ET GROUPES"
  apt update -y > /dev/null 2>&1
  apt install -y acl > /dev/null 2>&1

  for g in techniciens ingenieurs responsables; do getent group $g > /dev/null || groupadd $g; done
  creer() { id "$1" > /dev/null 2>&1 || useradd -m -s /bin/bash -G "$2" "$1"; echo "$1:Pass123!" | chpasswd; }
  creer tech1 techniciens; creer tech2 techniciens
  creer ing1 ingenieurs;   creer chef1 responsables

  appartient() { [[ " $(id -nG $1 2>/dev/null) " == *" $2 "* ]] && echo oui || echo non; }
  verif "tech1 est dans le groupe techniciens"  "$(appartient tech1 techniciens)"  oui
  verif "tech2 est dans le groupe techniciens"  "$(appartient tech2 techniciens)"  oui
  verif "ing1  est dans le groupe ingenieurs"   "$(appartient ing1 ingenieurs)"    oui
  verif "chef1 est dans le groupe responsables" "$(appartient chef1 responsables)" oui
  verif "commande setfacl disponible (paquet acl)" "$(command -v setfacl > /dev/null && echo oui || echo non)" oui
}

# ---------------- C. Dossiers ----------------
partie_C() {
  titre "C. DOSSIERS DE MAINTENANCE"
  mkdir -p $BASE/{Defibrillateurs,Respirateurs,Moniteurs,Rapports,Archives}
  touch $BASE/Defibrillateurs/suivi_defibrillateur.txt $BASE/Respirateurs/suivi_respirateur.txt $BASE/Moniteurs/suivi_moniteur.txt
  mkdir -p $BASE/Defibrillateurs/Intervention_001
  echo "Diagnostic : batterie faible" > $BASE/Defibrillateurs/Intervention_001/diagnostic.txt

  cp $BASE/Moniteurs/suivi_moniteur.txt $BASE/Rapports/copie_suivi.txt             # copier
  mv $BASE/Rapports/copie_suivi.txt $BASE/Archives/copie_suivi.txt                 # deplacer
  mv $BASE/Archives/copie_suivi.txt $BASE/Archives/ancien_suivi.txt                # renommer

  existe() { [ -e "$1" ] && echo oui || echo non; }
  for d in Defibrillateurs Respirateurs Moniteurs Rapports Archives; do
    verif "dossier $d existe" "$(existe $BASE/$d)" oui
  done
  verif "fichier de suivi (defibrillateurs)" "$(existe $BASE/Defibrillateurs/suivi_defibrillateur.txt)" oui
  verif "fichier de suivi (respirateurs)"    "$(existe $BASE/Respirateurs/suivi_respirateur.txt)" oui
  verif "fichier de suivi (moniteurs)"       "$(existe $BASE/Moniteurs/suivi_moniteur.txt)" oui
  verif "Intervention_001/diagnostic.txt"    "$(existe $BASE/Defibrillateurs/Intervention_001/diagnostic.txt)" oui
  verif "fichier copie, deplace, renomme (Archives/ancien_suivi.txt)" "$(existe $BASE/Archives/ancien_suivi.txt)" oui
  verif "recherche find -name diagnostic.txt" "$(find $BASE -name diagnostic.txt | wc -l)" 1
}

# ---------------- D. Permissions ----------------
# acces utilisateur dossier -> RW, R-, -- (R = lecture, W = ecriture)
acces() {
  local r=- w=-
  sudo -u "$1" ls "$2" > /dev/null 2>&1 && r=R
  if sudo -u "$1" touch "$2/.test_$1" 2> /dev/null; then w=W; rm -f "$2/.test_$1"; fi
  echo "$r$w"
}

partie_D() {
  titre "D. PERMISSIONS"
  chown chef1:responsables $BASE
  chown -R chef1:techniciens $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs
  chown -R chef1:ingenieurs  $BASE/Rapports $BASE/Archives
  chmod 755 $BASE
  chmod -R 770 $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs $BASE/Rapports
  chmod -R 750 $BASE/Archives
  setfacl -R -m g:ingenieurs:rx   $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs
  setfacl -R -m g:techniciens:rwx $BASE/Rapports

  echo "Droits des dossiers :"
  ls -l $BASE | tail -n +2 | awk '{printf "  %-12s %-9s %-11s %s\n", $1, $3, $4, $9}'
  echo
  echo "Legende : RW = lecture+ecriture | R- = lecture seule | -- = aucun acces"
  echo
  printf "  %-16s | %-12s | %-12s | %-12s\n" "Repertoire" "tech1" "ing1" "chef1"
  echo "  -----------------+--------------+--------------+-------------"

  tableau_ligne() {
    local d=$1; shift
    local users=(tech1 ing1 chef1) i=0 obt
    printf "  %-16s |" "$d"
    for att in "$@"; do
      obt=$(acces ${users[$i]} $BASE/$d)
      if [ "$obt" = "$att" ]; then printf " ${V}%-12s${N} |" "$obt  OK"; OK=$((OK+1))
      else printf " ${R}%-12s${N} |" "$obt != $att"; KO=$((KO+1)); fi
      i=$((i+1))
    done
    echo
  }
  tableau_ligne Defibrillateurs RW R- RW
  tableau_ligne Respirateurs    RW R- RW
  tableau_ligne Moniteurs       RW R- RW
  tableau_ligne Rapports        RW RW RW
  tableau_ligne Archives        -- R- RW
}

# ---------------- E. Umask ----------------
partie_E() {
  titre "E. UMASK"
  echo "  Umask actuel : $(umask)"
  echo "  Regle : dossier = 777 - umask  |  fichier = 666 - umask"
  echo
  for m in 022 027; do
    rm -rf /root/umask_$m
    ( umask $m; mkdir /root/umask_$m; touch /root/umask_$m/fichier.txt )
    if [ $m = 022 ]; then ad=755; af=644; else ad=750; af=640; fi
    verif "umask $m -> dossier  (droits $(stat -c %A /root/umask_$m))"             "$(stat -c %a /root/umask_$m)" $ad
    verif "umask $m -> fichier  (droits $(stat -c %A /root/umask_$m/fichier.txt))" "$(stat -c %a /root/umask_$m/fichier.txt)" $af
  done
}

# ---------------- F. Sauvegarde ----------------
partie_F() {
  titre "F. SAUVEGARDE SUR $DISK"
  lsblk
  if [ ! -b "$DISK" ]; then echo -e "${R}ERREUR : $DISK n'existe pas (ajouter un disque dans VirtualBox).${N}"; return; fi
  read -p "ATTENTION : $DISK va etre FORMATE. Continuer ? (oui/non) " rep
  [ "$rep" = "oui" ] || { echo "Annule."; return; }

  echo ',,L' | sfdisk "$DISK" > /dev/null 2>&1; sleep 1
  mkfs.ext4 -F "${DISK}1" > /dev/null 2>&1
  mkdir -p /mnt/Sauvegarde
  mount "${DISK}1" /mnt/Sauvegarde
  cp -a $BASE /mnt/Sauvegarde/

  verif "disque monte sur /mnt/Sauvegarde" "$(mountpoint -q /mnt/Sauvegarde && echo oui || echo non)" oui
  verif "sauvegarde identique a l'original" "$(diff -r $BASE /mnt/Sauvegarde/Maintenance > /dev/null && echo oui || echo non)" oui
  echo; echo "Contenu de la sauvegarde :"; ls -R /mnt/Sauvegarde/Maintenance | head -25
  umount /mnt/Sauvegarde
  verif "disque demonte proprement" "$(mountpoint -q /mnt/Sauvegarde && echo non || echo oui)" oui
}

nettoyer() {
  titre "NETTOYAGE"
  umount /mnt/Sauvegarde 2> /dev/null
  rm -rf $BASE /root/umask_022 /root/umask_027
  for u in tech1 tech2 ing1 chef1; do userdel -r $u 2> /dev/null; done
  for g in techniciens ingenieurs responsables; do groupdel $g 2> /dev/null; done
  echo "  Tout est supprime."
}

resume() {
  titre "RESULTAT FINAL"
  total=$((OK+KO))
  if [ $KO -eq 0 ]; then echo -e "  ${V}$OK / $total tests reussis : TOUT EST CORRECT${N}"
  else echo -e "  ${R}$OK / $total tests reussis, $KO erreur(s) a corriger${N}"; fi
  echo
}

if [ "$EUID" -ne 0 ]; then echo "Lancez avec sudo : sudo bash $0"; exit 1; fi

case "${1:-tout}" in
  B) partie_B; resume ;;
  C) partie_C; resume ;;
  D) partie_D; resume ;;
  E) partie_E; resume ;;
  F) partie_F; resume ;;
  nettoyer) nettoyer ;;
  tout) partie_B; partie_C; partie_D; partie_E; resume
        echo "Partie F (disque) : 'sudo bash $0 F' dans la VM VirtualBox." ;;
  *) echo "Usage : sudo bash $0 [B|C|D|E|F|nettoyer]" ;;
esac
