Pod::Spec.new do |s|
  s.name         = 'Chimp'
  s.version      = '1.0.0'
  s.summary      = 'Lossless time series compression for UInt16 and Float values'
  s.description  = 'Swift implementation of the Chimp XOR-based compression algorithm for time series data'
  s.homepage     = 'https://github.com/Hugo-Persson/chimp'
  s.license      = { :type => 'MIT' }
  s.author       = 'Hugo Persson'
  s.source       = { :git => 'https://github.com/Hugo-Persson/chimp.git', :tag => s.version.to_s }

  s.ios.deployment_target = '15.0'
  s.watchos.deployment_target = '10.0'

  s.swift_version = '5.9'
  s.source_files = 'chimp-swift/Sources/Chimp/**/*.swift'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
  }
end
