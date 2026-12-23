class TrainersController < ApplicationController
  load_and_authorize_resource
  before_action :set_trainer, only: [:show, :edit, :update, :destroy]

  # GET /Products
  # GET /Products.json
  # 로그인한 회원에게 같은 지점의 트레이너만 보여준다.
  def index
    @trainers = user_signed_in? ? Admin.where(branch_id: current_user.branch_id, is_trainer: true, enable: true).preload(:admin_picture).order(:name) : Admin.none
  end

  # GET /Products/1
  # GET /Products/1.json
  def show
  end

  # GET /Products/new
  def new
  end

  # GET /Products/1/edit
  def edit
  end

  # POST /Products
  # POST /Products.json
  def create
  end

  # PATCH/PUT /Products/1
  # PATCH/PUT /Products/1.json
  def update
  end

  # DELETE /Products/1
  # DELETE /Products/1.json
  def destroy
  end

  private
  # Use callbacks to share common setup or constraints between actions.
  def set_trainer
  end
end
