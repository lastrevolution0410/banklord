<?php
declare(strict_types=1);
/**
 * Banklord browser update assistant - existing installations only.
 * Upload this file to public/; it authenticates against the existing DB,
 * requires an unmodified release archive and backs up SQL + files outside webroot.
 * This is NOT a remotely self-updating endpoint.
 */
const BANKLORD_VERSION='1.17.4';
const BANKLORD_PAYLOAD_SHA256 = '7ac31772e0e6873e9d4a7ef71b072e86af4a5070ea159c2afa9f0c83f1bf7c15';
const BANKLORD_FILE_DIGESTS = [
    'backend/bin/bootstrap.php' => 'fecb24898873e1e77cd01f2a2827416c6f45db47dc32f03f17f0f07be5fe661d',
    'backend/public/app.css' => 'ca4ddd39a3d62f6b82a0d531e33aa0aba874d84bcaa024fd2fe6b6472a3095d9',
    'backend/public/app.html' => '6a179acbc25cf16b1e1c9cc8c8e5d2688719ff6bc52389eafe2519890e4f4e2c',
    'backend/public/app.js' => 'f359c2fa0cb7e19c8a7fe011b8df16f35070e711f5ba574e65ba8416fb850dd8',
    'backend/public/import.css' => '102ab8535ade1eb3e2f2dff92c1a2b5288e011527b00094d08a5aafc2b35e83c',
    'backend/public/import.html' => 'f98c790170cd69d00295ea1050da6b3e3d67958dfd0b63e81059081f822c3c76',
    'backend/public/import.js' => 'ad7b389f19845a459403cf6ef170293fb39879f17fda6ab3c429c97249e0fc09',
    'backend/public/index.php' => 'b6b9cd83a04103532581de9fb46215f9d0c3e800ec4603301e506e7ad0a050c7',
    'backend/public/locales.js' => '63dd79d07f4597e1095b0b1a5b312e513bf02bac0039b165aeea1e2628ed2d4f',
    'backend/sql/001_initial.sql' => '75d065bfcebe8fd62922ee71940cd459c12c2de72f3b485a293902231af53d24',
    'backend/sql/002_scan_staging.sql' => '01c7d6319c3c4ec355dded759e719d1070e0d3b690f0301aa8b965d7db612d23',
    'backend/sql/003_bridge_tokens.sql' => 'b5338b23cd43f1ff89ce001315fc58eb27f6774e0009dac03b19640377f6e65f',
    'backend/sql/004_members_and_comfort.sql' => '4ae300c3084572eee7c0d654d290fc6d8d440b460f7981d67172fdf16a907663',
    'backend/sql/005_procurement.sql' => 'd8ae7bdad0ab88b5e906686cb7f9c411982b8d520153cfd0e34168ed9e176c67',
    'backend/sql/006_peer_drafts.sql' => '3959c16d58b9530c9ac29c9e06f12c91a94eb2593c5ca34a5fccee8c7d989e7b',
    'backend/sql/007_item_localizations.sql' => 'a746b0313734bf53014f2813bcd5f13c2474450ee0781f98758ae93cd118f3cd',
    'backend/sql/008_automatic_scans.sql' => 'bd2890fd7327d691a699578348b38d3bf67f2e0aa03281283ec06ed1b4777d7f',
    'backend/sql/009_scan_retention.sql' => '3a2294e761d5491beb2948edfdb8b4e9768e3bafd35fd5eb990281b027f8bf8d',
    'backend/sql/010_member_order_tokens.sql' => '931069a252f5988d076ebf7a73ac734844c29b446535978adfba10b3a540ca8f',
    'backend/sql/011_release_publishing.sql' => '2d19f35ea10f24b670a5593d8182ba192d7a986ca57db871c447541e12088c60',
    'backend/sql/012_device_heartbeats.sql' => 'a222e6e220db8527c0675f19e9703f86314d9924506b62d13570fd77ed44f4eb',
    'backend/sql/013_banklord_identifiers.sql' => 'f8d7e5132958b2836fb55edb95be0c0d8883553c9845d803f99618de7a899db8',
    'backend/sql/014_order_recipient.sql' => '0c962f8bffb8ec9f362fa893aac5b5f63063f70fcb03bdb820147fa182a3d3f6',
    'backend/sql/015_member_claims.sql' => 'c7ffd33662f4e2735804ceebd445180771c70e1aa1127171668796b0a3065934',
    'backend/sql/016_feedback.sql' => 'cea3177ea8ef425bc667d2940300eedb370cb5900b42d9cd46221aaa004b4b3e',
    'backend/sql/017_order_rules.sql' => '0c12a6544eca7f15e6c887cd47f1d4499fb962abcbc4acfd5dcff5144677c7fd',
    'backend/sql/018_ledger_discord.sql' => 'e36c19042277a568ebf3ad4b0f5a082421935260d968e03f8b777799081d1f13',
    'backend/sql/019_operator.sql' => '61cb464faad3118e2d38f482f5c3fa78f521f627c9930ec8985552894fbe40fa',
    'backend/sql/020_self_signup.sql' => 'a6d8626b73a268fdb1b4ef8ffe7c53e71c78fab4740170cc9ba27ee7ff4c1d77',
    'backend/sql/021_mail.sql' => '3ad64b86c28ca637074740e69efd8ef529932533b53b9dc3235b73cfe9d1f043',
    'backend/sql/022_accounts.sql' => '9e751b405718a7c7eeaad07a73c144374ebbcb0232ed36fffa36743a359d07a7',
    'backend/sql/023_wanted.sql' => '08249c69bf76023954c395bc7b59b028eb3ecad6bba81c9ce000f8c557b2c96a',
    'backend/src/BankLedger.php' => '7a8575e40da5a54a66b26d0eab245897a20a63d69bc5818f54ac3af4e0f148d2',
    'backend/src/BridgeTokens.php' => '44a37c317846a1ef9a2659cf1b8c42289e0ac623d1770a50c8da33248cd2dc39',
    'backend/src/Claims.php' => '02181410a78cad6484d2999997655169548a8e76ad3940e518a4a07fdc4515ac',
    'backend/src/Community.php' => '758ee8fc449f3a6aea71c9e72b6f9e222df310cb810bc4d887bc9654d59b36ed',
    'backend/src/Config.php' => '74e8f8d8fdb38adf056143feab09372dac4f9752267fdb7a3617d03d13fe5823',
    'backend/src/Database.php' => '99ba9f3f26bc11c1185f517f20ded2407e8cec0e55cdff28938de3b51f117df8',
    'backend/src/Demo.php' => '661031720f32155b8a497268861ab9fb164b23d0505036cb99a84f973b35f91d',
    'backend/src/Discord.php' => '0355b5d0eb1bb4594076a1f237ac91f3e33eeb4464e553546b60e419784a1ffe',
    'backend/src/DocsPage.php' => 'a420d0452ff54c3a58b87f25323905e944aa463ba8b51c26c7a58abcd35d1e60',
    'backend/src/Domain.php' => '91192f72ec033de0e76c5c003e1aa055968cad6476371a43e61dc91d6e7b1dd2',
    'backend/src/Feedback.php' => 'a9f43165405fbdea53119df4041ae8509f0995d6c9e0a99b8c7de639b8c98ef6',
    'backend/src/GameFlavor.php' => '6fe133c06db140b022bb5814cfb48482e7908edc4ea884943018dc4547014601',
    'backend/src/Guilds.php' => 'dfa98a6fa51069f304fb83ffaa1b0364b04b61e5f9d2ce7c838257888863d669',
    'backend/src/IconMap.php' => '5ede1c33b8f14f41ad757633e07b4538c0d43f45d41b8755feb0bc1dcd2b97c3',
    'backend/src/IngameOrders.php' => '600f60fd2abe366510b401147e5c0507cbe9bcfbe50c600c50e2d147651a3143',
    'backend/src/Installer.php' => '6f010de13908dac04f3c4ea3185adb4e11ba477654190fc49276b36ea3560924',
    'backend/src/ItemAppearance.php' => '7d8f231f7bad301aae7d527569da2a3c55056478279a44e13453d57f2c5d2169',
    'backend/src/ItemMetadata.php' => 'b636475f3ebf4b4d278bfeb9dfbba58f63e37534b477c3c7523ccf617372a252',
    'backend/src/Mailer.php' => '38400b2c54f8190563d0875ed680505b5d18d6c4b146e0e54f59d0842d0a1b83',
    'backend/src/Operator.php' => '05f29a2f02e55f0a1c25e135e1a75977b27f4fe2877f21682d4318fedac1ea9c',
    'backend/src/OrderRules.php' => '9528281240b1f79bf71f7e1207832e48d42560ce7feb01c08b2f51b48b29122f',
    'backend/src/Orders.php' => '02e701ea540ef23c5929472819bf16448da8181691fc37f8edef3ca19cb0a032',
    'backend/src/PasswordReset.php' => 'ddc87344434612b0d18430d48ed17b61604a11297ca4baf96cfb8fa2b30c7496',
    'backend/src/PeerRelay.php' => '5d23b7d9c537ec55ba9cbc5353352feed255e390409483d9b19b55bb89204cf3',
    'backend/src/Preferences.php' => 'fbb9030c3c6e2150e7e9ef32568f2f2b7e3aa6bc498ace2f1d7b999ecc403d33',
    'backend/src/Procurement.php' => '7b4eb0e1f41042ecfcef89ac17f178fbdee9c78eeb95d5396934fdbbc4bf64ac',
    'backend/src/ReleasePublisher.php' => '4375c989ec35d69d3bcfff211b49919d7c0ac105d0db90b532fe66ad0a7f1939',
    'backend/src/SavedVariablesParser.php' => '32ab57281622909d17a6b724c7e5158e38338adce8dc7ae4d950f5bb10b84642',
    'backend/src/ScanImport.php' => '3d16cd8224f6b6586c2222ce20a68b63c850a2c07e3f01e7d0ad6bbabe18caf2',
    'backend/src/ScanStaging.php' => 'a0cde139466e12a55e6618622fdff5522b030cdf78dd2cdde94d77764920ed03',
    'backend/src/StockReconciliation.php' => '683ac06890c8b38077aff1281a9398de2dd6391815dde84521c80160c9cf6ec0',
    'backend/src/UpstreamUpdater.php' => '7af1aa325687c972101781b7b1b83cd8545563bdec0a7c084266a6d6e37dae80',
    'backend/src/Version.php' => '66d26289c6b08e64ff779785574a7d6e8be7c6313e903e99987faa907ebc6eb3',
    'backend/src/Wanted.php' => 'abae51cb48f11d3174493c5b8c23f1b84ef3763028df12dee02ad78fd0e8c9f7',
    'backend/src/WebUpdater.php' => '60c07a88cffc83b1670a249d012a07f67db7841025c8a124d2811087d3e8632d',
    'backend/src/doc_README.en.md' => '9771862013405da0a63803a2be3e03dce59d19f3cce4aacf1ac84d089fa0b587',
    'backend/src/doc_README.md' => '3366e1ca980644ee38a876e2647368d5cdff67d99f1a8982c3a11bb7a84574ef',
    'backend/src/doc_bankverwalter.en.md' => '819ee8541c775a1c60a6b51921c31e830b08d32cd247ee0151484c20ded2ce26',
    'backend/src/doc_bankverwalter.md' => '91a57c294cac8c312e22fe587d86282eb49d373cb22c16d408735209a9836152',
    'backend/src/doc_entwicklung.en.md' => 'f6826ae9e3e7b57ae0175ec4384e6e3241584ff070230b8e0cbbd0a0888bba7f',
    'backend/src/doc_entwicklung.md' => 'f7088a8859047b052e1c95b35484393c6a6d4e0fd59c02a19d1d4423ad78d945',
    'backend/src/doc_faq.en.md' => 'bea7667a861a18dbfbb883e00b2a4cd32a6bd06dc8f94959a13adcc2781a49d9',
    'backend/src/doc_faq.md' => 'b9ac3fce7308f0a51806ce8c67e3cc4619506b746caad9665e68ea958edbbb91',
    'backend/src/doc_gildenleiter.en.md' => '23b8740c776e461398c52e7a539209952189cd79622a10b3b0448cc627fc5836',
    'backend/src/doc_gildenleiter.md' => 'b3487debb9503119e0c72b29adcc023c3dd07dacd8a6d5a9869abc55a8ec9ad3',
    'backend/src/doc_installation.en.md' => 'e921be93e2419eb322cf7f50d30f1bb01e8afb79107ac46ab389a362bd0bacb7',
    'backend/src/doc_installation.md' => '4779617e6fdf9f885b8afd8b46448fdc7e756452bb69750eb38fdcc868a4408a',
    'backend/src/doc_mitglieder.en.md' => '46d19cce388068c2db43cdaed3c1367cca2a9c892cce00d472177d589577bf5b',
    'backend/src/doc_mitglieder.md' => '2ec499bee30dcc97af8d423c8a02ceb5b6b5c6c5899b01197b3e451bc7b8a08b',
    'backend/src/doc_neuigkeiten.en.md' => '6cbc9e8cd27e7d39b8a829205763ad2aa179922ac7054f61468827c6678e30e4',
    'backend/src/doc_neuigkeiten.md' => '00ef419f4ed29ca506ea5214d23040e5249bd51c6b6aa18abc55cabe8e77c593',
    'backend/src/doc_selbst-hosten.en.md' => '6e7421aa57fff2fc00e68e1e6deacf7f6e2bbe44bbde9fad752e95b5a2d816a6',
    'backend/src/doc_selbst-hosten.md' => 'f3a963c08cfc1b58c11077de0cb40dcb7e4fed8fee585188cd5fe77fbe451e70',
    'backend/src/doc_sicherheit.en.md' => '249795aa85b92d9fb8117fc11b55f541510f75ef720c4684f81a80728baad3b5',
    'backend/src/doc_sicherheit.md' => 'e2eac6535660d5b851bfcd0e0de7ea5f2fce3fa3fa7bd03b420f031547045856',
    'backend/src/docimg_banklord-logo.png' => '5c2363c0158d41c5c39b3f6af8d156f80869f38e1fde884c805327294bb707c1',
    'backend/src/docimg_companion-bereit.webp' => '910096f29a473aba8c5ab84176f12c274db2886783238e5f2c60f52de76f7ae3',
    'backend/src/docimg_companion-freischalten.webp' => '800f306e41c0af42f7b19755c9cc522017f0542c02b44da5ac8710923b1fe0c2',
    'backend/src/docimg_companion-verbindungscode.webp' => '6cd4a453774986c4dc24f4523450432f22ad7fa8dd7c41f4294f06df786774ba',
    'backend/src/docimg_ingame-auftraege.webp' => '814fd756da301b71323794cc69744b01bf68257f3194a5e07375ba7f650e6314',
    'backend/src/docimg_ingame-bank.webp' => '342c1588d00e6669ebcca1773e7aebcc1023be5e017b517459caca9c8e092df0',
    'backend/src/docimg_ingame-bestellt.webp' => '4b37e582ddea2731ed8b5120bae618750e8e43925984df1bfe18f0e51948c02b',
    'backend/src/docimg_ingame-mail.webp' => '7f30f7f637ed1c96e1f699bd07212ea68e8047ad6ef723fe47832479ab3ffa38',
    'backend/src/docimg_ingame-warenkorb.webp' => '12189318e0b41d794ec12be8d3b584280ce6c6da08228b983c7940780e683e96',
    'backend/src/docimg_setup-installieren.webp' => 'd6fbefbc4f9f8a306cbca2c5f226cfd199fb6d34ecb8d59128f80ef45c9a25c1',
    'backend/src/docimg_skizze-popup-manager.webp' => '71beaa5451bc17e41748b569678e6d11940dd25467640543be6564804950352b',
    'backend/src/docimg_skizze-popup-member.webp' => 'c9692c56c315ac07088c08f3c9365c8482cd971d66e8f4f353d385dbb61dd843',
    'backend/src/docimg_skizze-smartscreen.webp' => '14495e165f4fea531051afec2c72091dc834ddda36b8b9dcffc9221c658fa8d9',
    'backend/src/docimg_website-anmelden.webp' => '4e0f43ca1e4ff134bead8803d3fe6e8064b2e3d7269219f7a31e9367528a578f',
    'backend/src/docimg_website-auftraege.webp' => '4eabda3eda7acbc276233b0c215060cfa5365646fe48d3ead4d49ea620c7493d',
    'backend/src/docimg_website-betreiber-einstellungen.webp' => '0d5b2d4391c60bdf0f9febce3740d27effa2686c03496bb739fdfc245902d415',
    'backend/src/docimg_website-betreiber-konten.webp' => '7177eecd15af4d135b862b95212083f15c5b9f5722e232c84c9fcf17c24c6633',
    'backend/src/docimg_website-einladung.webp' => '485d5a2557d0c6efcf94236bb560a9807e540adb3d2f50592f1c8b237e3a2980',
    'backend/src/docimg_website-einstellungen.webp' => '9cd674530a739b52a735bcd686fc38ae67aacde283f01fe58897747cd9a4640a',
    'backend/src/docimg_website-erste-schritte.webp' => 'cafca7879879d2ea8deed7b016dc89ac7bac086e391014a949e6f24bcc0e4895',
    'backend/src/docimg_website-gegenstand.webp' => '64025ae2c6d723cbad4d1bbfc21638752991b73f534c0a66bc3a6ccf9b99925c',
    'backend/src/docimg_website-geschafft.webp' => '1bc427ef2c9d11566178346f63b0a4bf48b724eb991a1f9def5a5d85c27e9933',
    'backend/src/docimg_website-gesuche.webp' => '4bc63d278ca340b42b2c57a7ecace8a4b5555e406506b603f2be625cc1edfc56',
    'backend/src/docimg_website-gilde-anmelden.webp' => '6ccb7076f46bcf439d3aeda6a7a80396061e896158ddfb53dbb9a2bb3a24203d',
    'backend/src/docimg_website-gildenbank.webp' => '64025ae2c6d723cbad4d1bbfc21638752991b73f534c0a66bc3a6ccf9b99925c',
    'backend/src/docimg_website-hilfe.webp' => '966fdaf90b24b0bb1b5e4244cf998905ba0d101820e3c1f34ee9e5ce6c3e8ebb',
    'backend/src/docimg_website-inventur-start.webp' => '84a8b6a2897cbf340e1d5c44a159e7e75276960b551d584471833f2de9952c64',
    'backend/src/docimg_website-kassenbuch.webp' => '1a37b8accf6c30161a0e1b81f19c928c0d48f867f61fb49037c7478a5c140122',
    'backend/src/docimg_website-konto.webp' => '62e9b26c2d17af757e893c5cb718c9c2e92b602da18d03dceadff99dcacb9c57',
    'backend/src/docimg_website-meine-bestellungen.webp' => '99352d46981eb98cc87e4cd05ede7b9be7eee12534e8d93046fdb79795c6a2e0',
    'backend/src/docimg_website-mitglieder.webp' => 'f3d7a842a4f53e08d7e4efc17c4f12f6fedae23e5a72daeb5075fa0896cf9daf',
    'backend/src/docimg_website-mitteilungen.webp' => '10e043723ec7ba943bad4b4fea2b19f58265f863493457f9fe5b84bb025f6bb8',
    'backend/src/docimg_website-nachkauf.webp' => 'b64d6975a9bd442d98cbe0bc0ac3254f8af3fd802a9add0f13500715c45049b1',
    'backend/src/docimg_website-passwort-vergessen.webp' => 'b959de1a6886e99993f552404e3d6d2bdbdf2b05d456f2f367f28b3dfbd433ee',
    'backend/src/docimg_website-protokoll.webp' => '61e95527786d19fd0e8bb626de866db15f27096dc04f979e74f6c688383a09c5',
    'backend/src/docimg_website-scan-pruefen.webp' => '4d51d5775574eafe9b1ad32f6f2f1c6fefe5f3ef13ea15ea4f5fd8f7ce9b552c',
    'backend/src/docimg_website-scan-wartet.webp' => '9799db26de98eb64076471bb7d2efec866168aa1b71758212e3e706cdb7449fa',
    'backend/src/docimg_website-seitenhilfe.webp' => '5f7fcd9e27e431bfefc3d9df014cac729458dcd612785d963dbce7fbf5cd0a70',
    'backend/src/docimg_website-start.webp' => 'd9113f1308407767aa81b01ef95b097369d511ae8d6500ae14ef267403e7e47d',
    'backend/src/docimg_website-verbindungscode.webp' => '3a28c0eaae5aaffc7f774ecfdcdf2d8886aad0b6b5d42ad65fe2fb8a4fa4402b',
    'backend/src/docimg_website-verbrauch.webp' => 'ae207d1390505156cfac93806cd65e6543b271a8e27f84ebd61d109ad367a936',
    'backend/src/docimg_website-warenkorb.webp' => 'f36ef00a89006f59a06cf597735aed671ed6c8aad6b140422e7e8f7b617c7418',
    'backend/src/icon-filedata.tsv.gz' => '668d50315200dccb7e5728da372d90d136118ecb33474513792e81d5ab9c1832',
];
const BANKLORD_MAX_ARCHIVE_BYTES = 5242880;
const BANKLORD_MAX_BACKUP_SQL_BYTES = 41943040;
const BANKLORD_MAX_BACKUP_ROWS = 150000;
const BANKLORD_SESSION_LIFETIME = 1200;

ini_set('display_errors', '0');
ini_set('log_errors', '1');
ini_set('session.use_strict_mode', '1');
ini_set('session.use_only_cookies', '1');
ini_set('session.cookie_httponly', '1');
header('Cache-Control: no-store, max-age=0');
header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: no-referrer');
header('X-Frame-Options: DENY');
header('X-Robots-Tag: noindex, nofollow');
header("Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'");
$secure=(($_SERVER['HTTPS']??'')==='on'||($_SERVER['HTTPS']??'')==='1');
if(!$secure){http_response_code(403);exit('HTTPS erforderlich.');}
if(PHP_VERSION_ID<80200||!class_exists('ZipArchive')||!extension_loaded('pdo_mysql')||!extension_loaded('zlib')){
 http_response_code(503);exit('PHP >= 8.2, ZipArchive, pdo_mysql und zlib erforderlich.');
}
$root=dirname(__DIR__);
$private=$root.'/private';
if(!is_file($private.'/install.lock')||!is_file($private.'/config.local.php')){
 http_response_code(404);exit('Keine vorhandene Installation gefunden. Kein Erstinstaller.');
}
if(is_link(__FILE__)||is_link($private)||is_link($root)||realpath(__DIR__)!==realpath($root.'/public')){
 http_response_code(403);exit('Unsicherer Installationspfad.');
}
$config=require $private.'/config.local.php';
if(!is_array($config)) {http_response_code(503);exit('Private DB-Konfiguration ungültig.');}
foreach(['DB_HOST','DB_NAME','DB_USER','DB_PASS'] as $key){if(!isset($config[$key])||!is_string($config[$key])){http_response_code(503);exit('DB-Konfiguration unvollständig.');}}
if(!in_array($config['DB_HOST'],['localhost','127.0.0.1'],true)) {http_response_code(403);exit('Nur lokale MariaDB zulässig.');}
function db():PDO { global $config;
 return new PDO('mysql:host='.$config['DB_HOST'].';dbname='.$config['DB_NAME'].';charset=utf8mb4',$config['DB_USER'],$config['DB_PASS'],[
 PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC,
 PDO::ATTR_EMULATE_PREPARES=>false,PDO::ATTR_TIMEOUT=>8]);
}
function h($v):string {return htmlspecialchars((string)$v,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8');}
function fail_now(string $message):never {throw new RuntimeException($message);}
function csrf():void {if(!is_string($_POST['csrf']??null)||!hash_equals((string)$_SESSION['banklord_upgrade_csrf'],$_POST['csrf']))fail_now('Sitzung abgelaufen/CSRF-Prüfung fehlgeschlagen.');}
/** Failed-login throttle independent from browser session cookies. */
function login_throttle(bool $success=false):void {
 global $private;
 $ip=(string)($_SERVER['REMOTE_ADDR']??'unknown');
 $file=$private.'/.upgrade-login-'.hash('sha256',$ip);
 $fh=fopen($file,'c+');if(!$fh)fail_now('Login-Schutz temporär nicht verfügbar.');
 try {
  if(!flock($fh,LOCK_EX))fail_now('Login-Schutz gesperrt.');
  $state=json_decode(stream_get_contents($fh),true);
  if(!is_array($state)||!isset($state['start'])||time()-(int)$state['start']>900)$state=['start'=>time(),'attempts'=>0];
  if(!$success && (int)$state['attempts']>=5)fail_now('Zu viele Loginversuche: Bitte nach 15 Minuten erneut versuchen.');
  $state=$success?['start'=>time(),'attempts'=>0]:['start'=>(int)$state['start'],'attempts'=>(int)$state['attempts']+1];
  rewind($fh);ftruncate($fh,0);fwrite($fh,json_encode($state,JSON_THROW_ON_ERROR));fflush($fh);
  @chmod($file,0600);
 }finally {flock($fh,LOCK_UN);fclose($fh);}
}
function auth_user(PDO $pdo,string $email,string $password):int {
 if(strlen($email)>254||strlen($password)>512||$email===''||$password==='')return 0;
 $q=$pdo->prepare("SELECT u.id,u.password_hash FROM users u WHERE u.email=? AND EXISTS(SELECT 1 FROM guild_memberships m WHERE m.user_id=u.id AND m.role='admin' AND m.status='active') LIMIT 1");
 $q->execute([$email]);$user=$q->fetch();
 return $user && password_verify($password,$user['password_hash'])?(int)$user['id']:0;
}
function authed():bool{return isset($_SESSION['banklord_upgrade_admin'],$_SESSION['banklord_upgrade_time'])&&is_int($_SESSION['banklord_upgrade_admin'])&&time()-(int)$_SESSION['banklord_upgrade_time']<=BANKLORD_SESSION_LIFETIME;}
function ensure_admin(PDO $pdo):void {
 if(!authed())fail_now('Bitte erneut anmelden.');
 $q=$pdo->prepare("SELECT 1 FROM guild_memberships WHERE user_id=? AND role='admin' AND status='active' LIMIT 1");
 $q->execute([$_SESSION['banklord_upgrade_admin']]);if(!$q->fetchColumn())fail_now('Administratorberechtigung nicht mehr vorhanden.');
}
function verify_payload(string $path):array {
 if(!is_file($path)||filesize($path)>BANKLORD_MAX_ARCHIVE_BYTES||filesize($path)<1000)fail_now('Archiv fehlt oder überschreitet das Größenlimit.');
 if(!hash_equals(BANKLORD_PAYLOAD_SHA256,(string)hash_file('sha256',$path)))fail_now('Archivprüfsumme falsch: Bitte ausschließlich das mitgelieferte Payload '.BANKLORD_VERSION.' verwenden.');
 $zip=new ZipArchive();if($zip->open($path)!==true)fail_now('ZIP beschädigt.');
 $out=[];
 try {
   if($zip->numFiles!==count(BANKLORD_FILE_DIGESTS))fail_now('Anzahl der ZIP-Dateien falsch.');
   for($i=0;$i<$zip->numFiles;$i++){
     $stat=$zip->statIndex($i);$name=$stat['name']??'';
     if(!is_string($name)||!array_key_exists($name,BANKLORD_FILE_DIGESTS)||isset($out[$name])||!preg_match('~^backend/(?:public|src|sql|bin)/[A-Za-z0-9_.-]+$~D',$name))fail_now('Unzulässiger ZIP-Pfad.');
     if((int)$stat['size']<1||(int)$stat['size']>350000)fail_now('Ungültige Archivdateigröße.');
     $data=$zip->getFromIndex($i);
     if(!is_string($data)||strlen($data)!==(int)$stat['size']||!hash_equals(BANKLORD_FILE_DIGESTS[$name],hash('sha256',$data)))fail_now('Dateiprüfsumme ungültig: '.$name);
     $out[$name]=$data;
   }
 }finally{$zip->close();}
 if(count($out)!==count(BANKLORD_FILE_DIGESTS))fail_now('Archiv unvollständig.');
 return $out;
}
function assess(PDO $pdo,array $payload):array {
 global $root,$config,$private;
 $marker=$private.'/upgrade-version.json';
 if(is_file($marker)){
   $last=json_decode((string)file_get_contents($marker),true);
   if(is_array($last)&&($last['version']??'')===BANKLORD_VERSION)fail_now('Diese Version ist bereits installiert. Kein erneutes Upgrade erforderlich.');
 }
 foreach($payload as $name=>$data){
   $target=$root.'/'.substr($name,strlen('backend/'));
   if(!is_dir(dirname($target))||is_link($target)||is_link(dirname($target)))fail_now('Fehlendes/unsicheres Zielverzeichnis: '.$name);
   if(!is_writable(dirname($target)))fail_now('Zielverzeichnis nicht beschreibbar: '.$name);
 }
 $sets=[
  '004_members_and_comfort.sql'=>['guild_invitations','user_favorites','user_wishlists','user_order_templates'],
  '005_procurement.sql'=>['guild_restock_rules'],
  '006_peer_drafts.sql'=>['peer_order_drafts'],
  '007_item_localizations.sql'=>['item_client_metadata'],
  '008_automatic_scans.sql'=>['guild_scan_automation'],
  '009_scan_retention.sql'=>['scan_import_receipts'],
  '011_release_publishing.sql'=>['schema_migrations','release_publish_tokens','release_publications'],
  '012_device_heartbeats.sql'=>['device_heartbeats'],
 ];$pending=[];
 $q=$pdo->prepare('SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA=? AND TABLE_NAME=?');
 foreach($sets as $script=>$tables){
  $found=0;foreach($tables as $table){$q->execute([$config['DB_NAME'],$table]);if($q->fetchColumn())$found++;}
  if($found>0&&$found<count($tables))fail_now('Teilmigration erkannt: '.$script.'. Automatik zur Sicherheit gesperrt.');
  if($found===0)$pending[]=$script;
 }
 // 010 only widens an ENUM; detect it by the column definition.
 $col=$pdo->prepare("SELECT COLUMN_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=? AND TABLE_NAME='bridge_tokens' AND COLUMN_NAME='scope'");
 $col->execute([$config['DB_NAME']]);
 if(!str_contains((string)$col->fetchColumn(),'member.orders'))$pending[]='010_member_order_tokens.sql';
 // Data-only migrations from 013 on are recorded in schema_migrations.
 foreach(['013_banklord_identifiers.sql'] as $script){
  if(in_array('011_release_publishing.sql',$pending,true)){$pending[]=$script;continue;}
  $m=$pdo->prepare('SELECT 1 FROM schema_migrations WHERE name=?');$m->execute([$script]);if(!$m->fetchColumn())$pending[]=$script;
 }
 sort($pending);
 foreach(['users','guilds','guild_memberships','guild_stock','orders','stock_snapshots'] as $table){
  $q->execute([$config['DB_NAME'],$table]);if(!$q->fetchColumn())fail_now('Basistabelle fehlt: '.$table);
 }
 return $pending;
}
function sql_queries(string $sql):array {
 $clean=preg_replace('/^\s*--[^\r\n]*$/m','',$sql);
 if(!is_string($clean))fail_now('SQL ungültig.');
 return array_values(array_filter(array_map('trim',preg_split('/;\s*(?:\r?\n|$)/',$clean)?:[]),static fn($x)=>$x!==''));
}
function backup_database(PDO $pdo,string $destination):array {
 $gz=gzopen($destination,'wb6');if($gz===false)fail_now('SQL-Backup nicht anlegbar.');
 $bytes=0;$rows=0;
 $append=static function(string $line)use($gz,&$bytes):void{
  $bytes+=strlen($line);if($bytes>BANKLORD_MAX_BACKUP_SQL_BYTES)fail_now('Automatisches Datenbankbackup zu groß; Upgrade abgebrochen.');
  if(gzwrite($gz,$line)!==strlen($line))fail_now('SQL-Backup-Schreibfehler.');
 };
 try {
  $pdo->exec('SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ');
  $pdo->exec('START TRANSACTION WITH CONSISTENT SNAPSHOT');
  $append("-- Banklord Pre-Upgrade Database Backup / private / ".gmdate('c')."\nSET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS=0;\n");
  $tables=$pdo->query('SHOW FULL TABLES')->fetchAll(PDO::FETCH_NUM);
  foreach($tables as $meta){
   if(count($meta)<2||strtoupper((string)$meta[1])!=='BASE TABLE')continue;
   $table=(string)$meta[0];if(!preg_match('/^[A-Za-z0-9_]{1,64}$/D',$table))fail_now('Unzulässiger Tabellenname im Backup.');
   $ident='`'.$table.'`';
   $details=$pdo->query('SHOW CREATE TABLE '.$ident)->fetch(PDO::FETCH_NUM);
   if(!is_array($details)||!isset($details[1]))fail_now('CREATE TABLE fehlt.');
   $append("\nDROP TABLE IF EXISTS ".$ident.";\n".$details[1].";\n");
   $st=$pdo->query('SELECT * FROM '.$ident);$colNames=[];
   for($i=0;$i<$st->columnCount();$i++){
    $c=(string)$st->getColumnMeta($i)['name'];if(!preg_match('/^[A-Za-z0-9_]+$/D',$c))fail_now('Ungültiger Spaltenname.');$colNames[]='`'.$c.'`';
   }
   while(($row=$st->fetch(PDO::FETCH_NUM))!==false){
    if(++$rows>BANKLORD_MAX_BACKUP_ROWS)fail_now('Datenbank zu groß für den sicheren Browser-Export.');
    $values=[];foreach($row as $value){$values[]=$value===null?'NULL':$pdo->quote((string)$value);}
    $append('INSERT INTO '.$ident.' ('.implode(',',$colNames).') VALUES ('.implode(',',$values).");\n");
   }
  }
  $append("SET FOREIGN_KEY_CHECKS=1;\n");$pdo->commit();
 }catch(Throwable $e){if($pdo->inTransaction())$pdo->rollBack();gzclose($gz);@unlink($destination);throw $e;}
 gzclose($gz);@chmod($destination,0600);return ['rows'=>$rows,'raw_sql_bytes'=>$bytes];
}
function upgrade(PDO $pdo,array $payload,array $pending):array {
 global $root,$private;
 $lock=fopen($private.'/.browser-upgrade-lock','c+');
 if(!$lock||!flock($lock,LOCK_EX|LOCK_NB))fail_now('Ein anderer Aktualisierungsvorgang läuft.');
 $dir=$private.'/upgrades/backup-'.gmdate('Ymd-His').'-'.bin2hex(random_bytes(5));
 if(!is_dir($private.'/upgrades')&&!mkdir($private.'/upgrades',0700,true))fail_now('Backup-Basisverzeichnis nicht erstellbar.');
 if(!mkdir($dir,0700))fail_now('Backup-Verzeichnis nicht erstellbar.');
 try {
   // Backup *before* any SQL migrations or file replacements.
   $summary=backup_database($pdo,$dir.'/db-preupgrade.sql.gz');
   $old=[];
   foreach($payload as $name=>$data){
     $target=$root.'/'.substr($name,strlen('backend/'));
     if(is_file($target)){
       $relative=substr($name,strlen('backend/'));
       $backup=$dir.'/'.str_replace('/','--',$relative);
       if(!copy($target,$backup))fail_now('Dateisicherung fehlgeschlagen.');
       @chmod($backup,0600);$old[$target]=$backup;
     }
   }
   // Migrations are idempotency-gated; MariaDB DDL is NOT rollbackable.
   foreach($pending as $script){foreach(sql_queries($payload['backend/sql/'.$script]) as $query)$pdo->exec($query);}
   $written=[];
   try {
     // Replace entry point last, after all business code and assets are updated.
     $order=array_keys($payload);usort($order,static function($a,$b){return (($a==='backend/public/index.php')?1:0)<=> (($b==='backend/public/index.php')?1:0);});
     foreach($order as $name){
       $target=$root.'/'.substr($name,strlen('backend/'));
       $tmp=dirname($target).'/.'.basename($target).'.up-'.bin2hex(random_bytes(5));
       if(file_put_contents($tmp,$payload[$name],LOCK_EX)!==strlen($payload[$name]))fail_now('Schreiben fehlgeschlagen: '.$name);
       @chmod($tmp,str_starts_with($name,'backend/public/')?0644:0600);
       if(!rename($tmp,$target)){@unlink($tmp);fail_now('Dateiersatz fehlgeschlagen: '.$name);}
       $written[]=$target;
     }
     $marker=json_encode(['version'=>BANKLORD_VERSION,'at'=>gmdate('c'),'db_backup'=>basename($dir)],JSON_THROW_ON_ERROR);
     if(file_put_contents($private.'/upgrade-version.json',$marker,LOCK_EX)===false)fail_now('Versionsmarkierung fehlgeschlagen.');
     @chmod($private.'/upgrade-version.json',0600);
   }catch(Throwable $err){
     // File rollback; database rollback is NOT claimed.
     foreach(array_reverse($written) as $target){if(isset($old[$target]))copy($old[$target],$target);else @unlink($target);}
     throw $err;
   }
   return ['folder'=>$dir,'migrations'=>$pending,'file_count'=>count($payload),'backup'=>$summary];
 }finally{flock($lock,LOCK_UN);fclose($lock);}
}

session_name('banklord_session');
session_set_cookie_params(['lifetime'=>0,'path'=>'/','secure'=>true,'httponly'=>true,'samesite'=>'Lax']);
session_start();
if(!isset($_SESSION['banklord_upgrade_csrf']))$_SESSION['banklord_upgrade_csrf']=bin2hex(random_bytes(32));
$notice='';$error='';$result=null;
try {
 if($_SERVER['REQUEST_METHOD']==='POST'){
  csrf();$action=(string)($_POST['action']??'');$pdo=db();
  if($action==='login'){
    login_throttle();
    $_SESSION['upgrade_attempts']=(int)($_SESSION['upgrade_attempts']??0)+1;
    if($_SESSION['upgrade_attempts']>5)fail_now('Zu viele Versuche. Bitte Sitzung schließen und Zugang kontrollieren.');
    $uid=auth_user($pdo,trim((string)($_POST['email']??'')),(string)($_POST['password']??''));
    if(!$uid){usleep(350000);fail_now('Anmeldung fehlgeschlagen. Nur aktive Administratoren können aktualisieren.');}
    login_throttle(true);
    session_regenerate_id(true);$_SESSION['banklord_upgrade_csrf']=bin2hex(random_bytes(32));
    $_SESSION['banklord_upgrade_admin']=$uid;$_SESSION['banklord_upgrade_time']=time();$_SESSION['upgrade_attempts']=0;$notice='Administrator bestätigt.';
  }else{
    ensure_admin($pdo);
    if($action==='upload'){
      if(!isset($_FILES['payload'])||!is_array($_FILES['payload'])||($_FILES['payload']['error']??1)!==UPLOAD_ERR_OK)fail_now('Dateiupload fehlgeschlagen.');
      if((int)$_FILES['payload']['size']>BANKLORD_MAX_ARCHIVE_BYTES)fail_now('Archiv zu groß.');
      $incoming=$private.'/upgrades/incoming';if(!is_dir($incoming)&&!mkdir($incoming,0700,true))fail_now('Privater Upload-Ordner nicht erstellbar.');
      $dest=$incoming.'/bl-'.bin2hex(random_bytes(12)).'.zip';
      if(!move_uploaded_file((string)$_FILES['payload']['tmp_name'],$dest))fail_now('Upload nicht sicher speicherbar.');
      @chmod($dest,0600);
      try{$files=verify_payload($dest);$pending=assess($pdo,$files);}catch(Throwable $e){@unlink($dest);throw $e;}
      if(isset($_SESSION['banklord_upgrade_zip'])&&is_string($_SESSION['banklord_upgrade_zip']))@unlink($_SESSION['banklord_upgrade_zip']);
      $_SESSION['banklord_upgrade_zip']=$dest;$_SESSION['banklord_upgrade_time']=time();$notice='Archiv authentifiziert. '.count($files).' Dateien. Fehlende Migrationen: '.($pending?implode(', ',$pending):'keine').'.';
    }elseif($action==='apply'){
      $pass=(string)($_POST['password']??'');
      $q=$pdo->prepare('SELECT password_hash FROM users WHERE id=?');$q->execute([$_SESSION['banklord_upgrade_admin']]);
      if(!($hash=$q->fetchColumn())||!password_verify($pass,(string)$hash))fail_now('Administratorpasswort für Freigabe ungültig.');
      if(empty($_POST['confirm_backup'])||empty($_POST['confirm_maintenance']))fail_now('Bitte die beiden Sicherheitsbestätigungen setzen.');
      $zip=$_SESSION['banklord_upgrade_zip']??null;
      if(!is_string($zip)||!str_starts_with($zip,$private.'/upgrades/incoming/'))fail_now('Zuerst Paket hochladen.');
      $files=verify_payload($zip);$pending=assess($pdo,$files);
      @set_time_limit(180);$result=upgrade($pdo,$files,$pending);
      @unlink($zip);unset($_SESSION['banklord_upgrade_zip']);
      $notice='Update erfolgreich abgeschlossen: '.BANKLORD_VERSION.'. '.count($pending).' Migration(en), '.$result['file_count'].' Dateien. SQL-Backup im privaten Serverordner. Bitte Installerdatei entfernen.';
      // installer remains locked for same version; remove file manually if unlink is denied.
      @unlink(__FILE__);
    }else fail_now('Unbekannte Aktion.');
  }
 }
}catch(Throwable $e){$error=$e->getMessage();error_log('Banklord updater: '.get_class($e).' (operation failed)');}
$authenticated=authed();
?><!doctype html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Banklord – Web-Update</title>
<style>body{margin:0;background:#0e1726;color:#edf4ff;font:16px/1.5 system-ui,Arial,sans-serif}main{max-width:790px;margin:25px auto;padding:20px}section{background:#172338;border:1px solid #334866;padding:22px;border-radius:15px;margin-bottom:18px}h1{font-size:27px}h2{font-size:19px}label{display:block;margin:13px 0 5px;font-weight:600}input[type=email],input[type=password],input[type=file]{background:#0c1828;border:1px solid #55739a;border-radius:8px;color:white;padding:12px;box-sizing:border-box;width:100%}input[type=checkbox]{width:auto;margin-right:8px}button{background:#3981c4;border:0;padding:12px 18px;color:white;border-radius:9px;font-weight:700;cursor:pointer;margin-top:18px}.notice{color:#c5d9eb}.error{background:#592833;padding:15px;border-radius:9px}.ok{background:#204b3d;padding:15px;border-radius:9px}small{color:#b8c7d8}strong{color:#fff}code{font-family:ui-monospace,monospace;overflow-wrap:anywhere}
/* Universal Classic update installer UI: visual parity with Banklord Web */
body{background:radial-gradient(ellipse at 45% -10%,#383228,#101010 63%,#090908);color:#eee5d1;font:14px/1.48 Arial,"Trebuchet MS",sans-serif}
main{max-width:950px;margin:14px auto;padding:15px}
section{background:linear-gradient(#191816,#0a0a0a);border:4px ridge #655f56;border-radius:1px;padding:18px 20px;margin-bottom:12px;box-shadow:inset 0 0 0 1px #110e09}
h1{font-size:22px;font-weight:500;color:#f6cf7c;border-bottom:3px groove #72614e;padding:10px 0 16px;text-shadow:0 1px 3px #000}
h2{color:#d4b36a;font-size:16px;font-weight:500}
label{color:#e9d9bc}
input[type=email],input[type=password],input[type=file]{background:#090909;border:1px solid #70624d;color:#fff4df;border-radius:1px;padding:10px}
button{background:linear-gradient(#7c1009,#4d0804 70%,#260905);border:2px ridge #8a6d52;color:#f9df9c;border-radius:2px;font-weight:600;box-shadow:inset 0 1px #b34f2d}
button:hover{border-color:#caa15b;background:linear-gradient(#962210,#590904)}
.notice{color:#cfc3ac}.ok{background:#173322;border:1px solid #5e936a}.error{background:#4d171a;border:1px solid #ad5959}
small{color:#c0b49f}strong{color:#f3dfa9}
@media(max-width:650px){main{padding:8px;margin:0}section{padding:12px}h1{font-size:19px}}
</style></head><body><main>
<h1>Banklord · Browser-Update <?=h(BANKLORD_VERSION)?></h1>
<p class="notice">Nur für eine <strong>bestehende</strong> Installation. Keine SSH-Verbindung erforderlich. Die Datenbank wird nicht neu angelegt.</p>
<?php if($error!==''):?><p class="error" role="alert"><?=h($error)?></p><?php endif;?>
<?php if($notice!==''):?><p class="ok" role="status"><?=h($notice)?></p><?php endif;?>
<?php if(!$authenticated):?>
<section><h2>1. Als Administrator anmelden</h2><form method="post"><input type="hidden" name="csrf" value="<?=h($_SESSION['banklord_upgrade_csrf'])?>"><input type="hidden" name="action" value="login"><label for="email">Administrator-E-Mail</label><input id="email" name="email" type="email" required autocomplete="username"><label for="pwd">Passwort</label><input id="pwd" name="password" type="password" required autocomplete="current-password"><button>Weiter</button></form></section>
<?php elseif($result===null):?>
<section><h2>2. Geprüftes Projektpaket hochladen</h2><p>Verwende ausschließlich <code>Banklord-Web-Payload-<?=h(BANKLORD_VERSION)?>.zip</code> – es wird vollständig anhand fester Prüfsummen geprüft.</p><form method="post" enctype="multipart/form-data"><input type="hidden" name="csrf" value="<?=h($_SESSION['banklord_upgrade_csrf'])?>"><input type="hidden" name="action" value="upload"><label for="archive">Webanwendung-Archiv</label><input id="archive" name="payload" type="file" accept=".zip,application/zip" required><button>Prüfen und vorbereiten</button></form></section>
<?php if(isset($_SESSION['banklord_upgrade_zip'])&&is_string($_SESSION['banklord_upgrade_zip'])&&is_file($_SESSION['banklord_upgrade_zip'])):?>
<section><h2>3. Gesichertes Update durchführen</h2><p>Der Assistent erstellt vor Änderungen automatisch ein komprimiertes SQL-Backup sowie Dateisicherungen <strong>außerhalb von public/</strong>. Bei zu großer Datenbank wird das Update abgebrochen.</p><p class="notice">Für die Wiederherstellung nach teilweise ausgeführten SQL-Migrationen muss der private SQL-Dump gegebenenfalls über KAS eingespielt werden. Ein vollständiger Datenbank-Rollback kann nicht garantiert werden.</p>
<form method="post"><input type="hidden" name="csrf" value="<?=h($_SESSION['banklord_upgrade_csrf'])?>"><input type="hidden" name="action" value="apply"><label><input type="checkbox" name="confirm_backup" required value="1">Ich habe außerdem eine unabhängige Datenbanksicherung außerhalb des Webspaces.</label><label><input type="checkbox" name="confirm_maintenance" required value="1">Ich bestätige das kurze Wartungsfenster und habe die aktuelle Anwendung gesichert.</label><label for="pass2">Administratorpasswort erneut eingeben</label><input id="pass2" type="password" name="password" required autocomplete="current-password"><button>Geprüftes Update installieren</button></form></section>
<?php endif;?>
<?php endif;?>
<section><h2>Schutzmaßnahmen</h2><p><small>HTTPS-Pflicht · Administratorrolle und Passwort · CSRF-Schutz · geprüfte ZIP-Prüfsummen · keine externe Datenbankverbindung · Dateisperre gegen Parallelupdates · SQL- und Dateisicherungen außerhalb des Webroots · kein Ausführen fremder ZIP-Inhalte</small></p><p><small>Nach erfolgreicher Aktualisierung bitte die Installerdatei kontrollieren und löschen, falls sie sich nicht selbst entfernen konnte.</small></p></section></main></body></html>
