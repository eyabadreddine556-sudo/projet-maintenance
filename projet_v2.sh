#!/bin/bash
# =====================================================
#  MINI-PROJET 2 - Maintenance biomedicale  (version 2)
# =====================================================
#  sudo bash projet_v2.sh            -> tout lancer (B a E)
#  sudo bash projet_v2.sh B          -> une seule partie (B, C, D, E ou F)
#  sudo bash projet_v2.sh F          -> sauvegarde sur le 2e disque
#  sudo bash projet_v2.sh nettoyer   -> tout supprimer et recommencer
# =====================================================

BASE=/Maintenance
DISK=/dev/sdb            # 2e disque : verifier avec lsblk

titre() { echo; echo "=== $1 ==="; }

# ---------- B. Groupes et utilisateurs ----------
partie_B() {
  titre "B. Groupes et utilisateurs"
  apt install -y acl > /dev/null 2>&1

  for g in techniciens ingenieurs responsables; do
    getent group $g > /dev/null || groupadd $g
  done

  creer_user() {      # $1 = nom, $2 = groupe
    id "$1" > /dev/null 2>&1 || useradd -m -s /bin/bash -G "$2" "$1"
    echo "$1:Pass123!" | chpasswd
  }
  creer_user tech1 techniciens
  creer_user tech2 techniciens
  creer_user ing1  ingenieurs
  creer_user chef1 responsables

  for u in tech1 tech2 ing1 chef1; do id $u; done
}

# ---------- C. Dossiers de maintenance ----------
partie_C() {
  titre "C. Dossiers de maintenance"
  mkdir -p $BASE/{Defibrillateurs,Respirateurs,Moniteurs,Rapports,Archives}

  touch $BASE/Defibrillateurs/suivi_defibrillateur.txt
  touch $BASE/Respirateurs/suivi_respirateur.txt
  touch $BASE/Moniteurs/suivi_moniteur.txt

  mkdir -p $BASE/Defibrillateurs/Intervention_001
  echo "Diagnostic : batterie faible" > $BASE/Defibrillateurs/Intervention_001/diagnostic.txt

  # copier, deplacer, renommer
  cp $BASE/Moniteurs/suivi_moniteur.txt $BASE/Rapports/copie_suivi.txt
  mv $BASE/Rapports/copie_suivi.txt     $BASE/Archives/copie_suivi.txt
  mv $BASE/Archives/copie_suivi.txt     $BASE/Archives/ancien_suivi.txt

  echo "--- Recherche par nom ---";       find $BASE -name "diagnostic.txt"
  echo "--- Recherche par extension ---"; find $BASE -name "*.txt"
}

# ---------- D. Permissions ----------
tester() {   # $1=utilisateur  $2=commande  $3=attendu (OK ou REFUSE)  $4=description
  if sudo -u "$1" bash -c "$2" > /dev/null 2>&1; then r=OK; else r=REFUSE; fi
  if [ "$r" = "$3" ]; then echo "[PASS] $4"; else echo "[FAIL] $4 (obtenu : $r)"; fi
}

partie_D() {
  titre "D. Permissions"
  # Proprietaire = chef1 ; groupe = celui qui travaille dans le dossier
  chown chef1:responsables $BASE
  chown -R chef1:techniciens $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs
  chown -R chef1:ingenieurs  $BASE/Rapports $BASE/Archives

  chmod 755 $BASE
  chmod -R 770 $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs $BASE/Rapports
  chmod -R 750 $BASE/Archives        # techniciens : aucun acces

  # Droits en plus pour un 2e groupe (ACL)
  setfacl -R -m g:ingenieurs:rx   $BASE/Defibrillateurs $BASE/Respirateurs $BASE/Moniteurs
  setfacl -R -m g:techniciens:rwx $BASE/Rapports

  echo "--- Droits obtenus ---"
  ls -l $BASE

  echo "--- Tests (PASS = comportement attendu) ---"
  tester tech1 "ls $BASE/Archives"              REFUSE "tech1 ne peut PAS lire Archives"
  tester tech1 "touch $BASE/Moniteurs/t1.txt"   OK     "tech1 peut ecrire dans Moniteurs"
  tester tech1 "touch $BASE/Rapports/t1.txt"    OK     "tech1 peut ecrire dans Rapports"
  tester ing1  "ls $BASE/Archives"              OK     "ing1 peut lire Archives"
  tester ing1  "ls $BASE/Moniteurs"             OK     "ing1 peut lire Moniteurs"
  tester ing1  "touch $BASE/Moniteurs/t2.txt"   REFUSE "ing1 ne peut PAS modifier Moniteurs"
  tester ing1  "touch $BASE/Rapports/t2.txt"    OK     "ing1 peut ecrire dans Rapports"
  tester chef1 "touch $BASE/Archives/t3.txt"    OK     "chef1 peut ecrire dans Archives"

  # supprimer les fichiers de test
  rm -f $BASE/Moniteurs/t?.txt $BASE/Rapports/t?.txt $BASE/Archives/t?.txt
}

# ---------- E. Umask ----------
partie_E() {
  titre "E. Umask"
  echo "Umask actuel : $(umask)"

  for m in 022 027; do
    rm -rf /tmp/umask_$m
    ( umask $m
      mkdir /tmp/umask_$m
      touch /tmp/umask_$m/fichier.txt )
    echo "--- umask $m ---"
    ls -ld /tmp/umask_$m
    ls -l  /tmp/umask_$m/fichier.txt
  done
  echo
  echo "Explication : dossier = 777 - umask ; fichier = 666 - umask"
  echo "  022 -> dossier 755, fichier 644"
  echo "  027 -> dossier 750, fichier 640"
}

# ---------- F. Sauvegarde sur le 2e disque ----------
partie_F() {
  titre "F. Sauvegarde sur $DISK"
  lsblk
  if [ ! -b "$DISK" ]; then
    echo "ERREUR : $DISK n'existe pas. Ajoutez un disque dans VirtualBox ou changez DISK."
    return
  fi
  echo
  read -p "ATTENTION : $DISK va etre FORMATE. Continuer ? (oui/non) " rep
  [ "$rep" = "oui" ] || { echo "Annule."; return; }

  echo ',,L' | sfdisk "$DISK"
  sleep 1
  mkfs.ext4 -F "${DISK}1"
  mkdir -p /mnt/Sauvegarde
  mount "${DISK}1" /mnt/Sauvegarde
  cp -a $BASE /mnt/Sauvegarde/

  echo "--- Contenu de la sauvegarde ---"
  ls -R /mnt/Sauvegarde/$(basename $BASE) | head -30
  umount /mnt/Sauvegarde
  echo "--- Disque demonte ---"
  lsblk
}

# ---------- Nettoyage ----------
nettoyer() {
  titre "Nettoyage"
  umount /mnt/Sauvegarde 2>/dev/null
  rm -rf $BASE /tmp/umask_022 /tmp/umask_027
  for u in tech1 tech2 ing1 chef1; do userdel -r $u 2>/dev/null; done
  for g in techniciens ingenieurs responsables; do groupdel $g 2>/dev/null; done
  echo "Tout est supprime."
}

# ---------- Lancement ----------
if [ "$EUID" -ne 0 ]; then echo "Lancez avec sudo : sudo bash $0"; exit 1; fi

case "${1:-tout}" in
  B) partie_B ;;
  C) partie_C ;;
  D) partie_D ;;
  E) partie_E ;;
  F) partie_F ;;
  nettoyer) nettoyer ;;
  tout) partie_B; partie_C; partie_D; partie_E
        echo; echo "Partie F (disque) : lancez 'sudo bash $0 F' dans la VM VirtualBox." ;;
  *) echo "Usage : sudo bash $0 [B|C|D|E|F|nettoyer]" ;;
esac
