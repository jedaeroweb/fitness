class MessagesController < ApplicationController
  load_and_authorize_resource
  before_action :set_message, only: [:show, :edit, :update, :destroy]

  # GET /Products
  # GET /Products.json
  def index
    # 내가 받은 메세지와 우리 지점 전체에 보낸 메세지만 보여준다.
    received = MessageReceiver.where(user_id: current_user.id, enable: true).select(:message_id)
    scope = Message.where(enable: true, id: received)
                   .or(Message.where(enable: true, branch_id: current_user.branch_id).where.not(send_all: 0).where(created_at: current_user.created_at..))

    @message_count = scope.count
    @messages = scope.preload(:message_content).page(params[:page]).per(params[:per_page]).order('id desc')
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
  def set_message
    received = MessageReceiver.where(user_id: current_user.id, enable: true).select(:message_id)
    @message = Message.where(id: received).find(params[:id])
  end
end
