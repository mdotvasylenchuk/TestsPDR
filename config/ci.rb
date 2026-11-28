CI.run do
  step "Question bank integrity", "bin/rails pdr:verify"
  step "Dataset tests", "bundle exec ruby test/unit/pdr_dataset_test.rb"
  step "Question view tests", "bundle exec ruby test/unit/question_rendering_test.rb"
  step "Exam view tests", "bundle exec ruby test/unit/exam_rendering_test.rb"
  step "Statistics view tests", "bundle exec ruby test/unit/statistics_rendering_test.rb"
  step "Authentication view tests", "bundle exec ruby test/unit/authentication_rendering_test.rb"
  step "Prepare test database", "env RAILS_ENV=test bin/rails db:create db:migrate"
  step "Rails tests", "bin/rails test"
end
