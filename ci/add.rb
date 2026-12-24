require 'xcodeproj'
p=Xcodeproj::Project.open('Vinyyl.xcodeproj'); app=p.targets.first
t=p.new_target(:ui_test_bundle,'UITests',:ios,'18.0'); f=p.main_group.new_file('ci/Tests.swift'); t.add_file_references([f]); t.add_dependency(app)
t.build_configurations.each{|c| c.build_settings.merge!('TEST_TARGET_NAME'=>'Vinyyl','PRODUCT_BUNDLE_IDENTIFIER'=>'ci.uitests','GENERATE_INFOPLIST_FILE'=>'YES','SWIFT_VERSION'=>'5.0','PRODUCT_NAME'=>'UITests')}
p.save; s=Xcodeproj::XCScheme.new; s.configure_with_targets(app,t); s.save_as(p.path,'CI',true)
