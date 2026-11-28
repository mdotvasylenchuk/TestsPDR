class QuestionImagesController < ApplicationController
  def show
    image = QuestionImage.find(params[:id])
    path = Pdr::Dataset.new.image_path(image.source_path)
    expires_in 1.day, public: true
    send_file path, type: path.extname == ".png" ? "image/png" : "image/jpeg", disposition: "inline"
  end
end
