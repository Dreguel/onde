Pod::Spec.new do |s|
  s.name             = 'onde_native'
  s.version          = '0.0.1'
  s.summary          = 'Fonctions natives UTOPIA'
  s.description      = 'AirPlay (lecteur natif) et icone alternative.'
  s.homepage         = 'https://github.com/Dreguel/onde'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Dreguel' => 'dreguel01@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
