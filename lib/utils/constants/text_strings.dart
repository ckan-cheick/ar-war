/// Tous les textes de l'application (un seul endroit : traduction et maintenance faciles).
class AppTexts {
  AppTexts._();

  static const String appName = 'AR WAR';

  /// La même que dans pubspec.yaml (vérifié par un test).
  static const String version = '1.7.1';

  // Général
  static const String continueLabel = 'Continuer';
  static const String skip = 'Passer';
  static const String start = 'Commencer';
  static const String retry = 'Réessayer';

  // Onboarding
  static const String onboardingTitle = 'Une app propre dès le premier jour';
  static const String onboardingHook = 'Structure par fonctionnalités, 3 thèmes, zéro ombre.';
  static const String onboardingEmphasis = 'propre';

  // Authentification
  static const String loginTitle = 'Bon retour';
  static const String loginSubtitle = 'Connecte-toi pour continuer.';
  static const String signupTitle = 'Créer un compte';
  static const String signupSubtitle = 'Quelques secondes suffisent.';
  static const String loginAction = 'Se connecter';
  static const String signupAction = 'Créer mon compte';
  static const String noAccount = 'Pas encore de compte ? Inscris-toi';
  static const String haveAccount = 'Déjà un compte ? Connecte-toi';
  static const String fieldName = 'Nom complet';
  static const String fieldEmail = 'Adresse e-mail';
  static const String fieldPassword = 'Mot de passe';
  static const String loginFailed = 'Connexion impossible';

  // Accueil
  static const String homeTitle = 'Accueil';
  static const String homeEmptyTitle = 'Rien ici pour l\'instant';
  static const String homeEmptyMessage = 'Ajoute ta première fonctionnalité dans lib/features/.';

  // Réglages
  static const String settingsTitle = 'Réglages';
  static const String themeSection = 'Thème';
  static const String themeSystem = 'Automatique';
  static const String themeLight = 'Clair';
  static const String themeDark = 'Sombre';
  static const String themeBlack = 'Black (OLED)';
  static const String hapticsLabel = 'Vibrations';
  static const String logout = 'Se déconnecter';
  static const String logoutConfirmTitle = 'Se déconnecter ?';
  static const String logoutConfirmMessage = 'Tu devras te reconnecter pour continuer.';
}

/// Textes des menus du jeu.
abstract final class GameTexts {
  // Sécurité
  static const safetyTitle = 'Avant de jouer';
  static const safetyRules = [
    'Dégage le sol. Tu vas bouger en regardant ton écran.',
    'Ne joue jamais sur une route, dans un escalier ou près du vide.',
    'Joue seulement avec des gens d\'accord. Un inconnu n\'est pas une cible.',
    'Pas en public avec un objet qui ressemble à une vraie arme.',
  ];
  static const safetyCamera = 'Le jeu a besoin de la caméra. Les images restent sur ton téléphone.';
  static const safetyOk = 'J\'ai compris';

  // Menu
  static const survivalHook = 'Des drones envahissent la pièce. Tiens le plus de vagues possible.';
  static const trainingHook = 'Vise une vraie personne. Un seul téléphone suffit.';
  static const duelHook = 'Chacun son téléphone, sur le même Wi-Fi. De 2 à 8 joueurs.';
  static const arsenal = 'Arsenal';
  static const settings = 'Réglages';
  static const equip = 'Équiper';
  static const equipped = 'Équipée';

  // Multijoueur
  static const duelTitle = 'Duel réel';
  static const yourName = 'Ton nom de joueur';
  static const create = 'Créer une partie';
  static const createHook = 'Les autres te rejoignent avec un code.';
  static const join = 'Rejoindre';
  static const codeLabel = 'Code de la partie';
  static const codeWrong = 'Code incorrect. Vérifie les caractères.';
  static const searching = 'Recherche des parties sur ce Wi-Fi…';
  static const noWifi = 'Connecte-toi à un Wi-Fi, ou active le partage de connexion.';
  static const hostFailed = 'Impossible de créer la partie. Vérifie le Wi-Fi.';
  static const joinFailed = 'Partie introuvable. Vérifie que vous êtes sur le même Wi-Fi.';
  static const waitingPlayers = 'En attente d\'autres joueurs';
  static const waitingHost = 'L\'hôte lance la partie';
  static const launch = 'Lancer la partie';
  static const scan = 'Scanner les tenues';
  static const scanWhy = 'À plus de 2, le jeu reconnaît chacun à la couleur de ses vêtements.';
  static const scanHow = 'Choisis un joueur, puis garde-le au centre de l\'image.';
  static const leaveTitle = 'Quitter la partie ?';
  static const leaveMessage = 'Si tu es l\'hôte, la partie s\'arrête pour tout le monde.';
  static const leave = 'Quitter';

  // Réglages
  static const volume = 'Volume';
  static const vibration = 'Vibrations';
  static const aimAssist = 'Aide à la visée';
  static const aimAssistHook = 'Le viseur accroche un peu mieux les cibles.';
  static const sharpCamera = 'Caméra haute définition';
  static const sharpCameraHook = 'Image plus nette. À éviter sur un téléphone lent.';

  // Partie
  static const resume = 'Reprendre';
  static const pause = 'Pause';
  static const quit = 'Quitter la partie';
  static const loading = 'Chargement de l\'arme';
  static const cameraDenied = 'Caméra refusée : tu joues dans un décor virtuel. Autorise-la dans les réglages du téléphone.';
  static const cameraMissing = 'Caméra indisponible : tu joues dans un décor virtuel.';

  // Résultat
  static const replay = 'Rejouer';
  static const menu = 'Menu';
  static const toRoom = 'Retour au salon';
}
